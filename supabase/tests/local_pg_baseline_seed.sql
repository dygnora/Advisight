-- ============================================================================
-- Local PostgreSQL 17.12 Isolated Baseline Seed (FASE 4.1.1 Verification ONLY)
-- Target Database: advisight_phase4_staging_test (TERPISAH dari advisight_restore_validation)
-- Mereplikasi skema 19 tabel + view + trigger + 36 policy + 2 RPC legacy dari
-- snapshot baseline vzrbpjrfkenhziufqvrq agar migration 0001..0006 dapat diuji nyata.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Roles Supabase minimal jika belum ada di cluster lokal
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'anon') THEN
    CREATE ROLE anon NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'authenticated') THEN
    CREATE ROLE authenticated NOLOGIN;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'service_role') THEN
    CREATE ROLE service_role NOLOGIN BYPASSRLS;
  END IF;
END
$$;

GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;

-- 2. Mock Auth Schema (Supabase GoTrue compatible columns)
CREATE SCHEMA IF NOT EXISTS auth;
GRANT USAGE ON SCHEMA auth TO anon, authenticated, service_role;

CREATE TABLE auth.users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text UNIQUE,
  email_confirmed_at timestamptz NULL,
  raw_user_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  raw_app_meta_data jsonb NOT NULL DEFAULT '{}'::jsonb,
  aud text DEFAULT 'authenticated',
  role text DEFAULT 'authenticated',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE OR REPLACE FUNCTION auth.uid()
RETURNS uuid
LANGUAGE sql
STABLE
AS $$
  SELECT nullif(current_setting('request.jwt.claims', true)::jsonb ->> 'sub', '')::uuid;
$$;
GRANT EXECUTE ON FUNCTION auth.uid() TO anon, authenticated, service_role;

-- 3. Default ACL baseline postgres (meniru baseline vzrbpjrfkenhziufqvrq)
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON TABLES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON SEQUENCES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  GRANT ALL ON FUNCTIONS TO anon, authenticated, service_role;

-- 4. Public Enums baseline (sebelum Migration 0001..0006)
CREATE TYPE public.user_role AS ENUM ('admin', 'interviewer');
CREATE TYPE public.class_type AS ENUM ('Reguler', 'Malam', 'Shift');
CREATE TYPE public.assessment_status AS ENUM ('DRAFT', 'SUBMITTED', 'LOCKED');
CREATE TYPE public.attendance_status AS ENUM ('NOT_STARTED', 'IN_PROGRESS', 'COMPLETE');

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  new.updated_at = now();
  RETURN new;
END;
$$;

-- 5. 19 Tabel Dasar Baseline
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL,
  role public.user_role NOT NULL DEFAULT 'interviewer'::public.user_role,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.study_programs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL UNIQUE,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.concentrations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  study_program_id uuid NOT NULL REFERENCES public.study_programs(id),
  name text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, study_program_id),
  UNIQUE (study_program_id, name)
);

CREATE TABLE public.respondents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  respondent_code text NOT NULL UNIQUE,
  full_name text NOT NULL,
  nim text NOT NULL UNIQUE,
  class_type public.class_type NOT NULL,
  study_program_id uuid NOT NULL,
  concentration_id uuid NOT NULL,
  cohort_year integer NOT NULL CHECK (cohort_year BETWEEN 2000 AND 2100),
  consent_obtained boolean NOT NULL DEFAULT false,
  created_by uuid NULL REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (concentration_id, study_program_id)
    REFERENCES public.concentrations(id, study_program_id)
);

CREATE TABLE public.instruments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  version text NOT NULL,
  reference_title text NULL,
  reference_doi text NULL,
  scale_type text NOT NULL DEFAULT 'Likert',
  scale_count integer NOT NULL DEFAULT 4 CHECK (scale_count > 0),
  is_active boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (name, version)
);

CREATE TABLE public.questions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id uuid NOT NULL REFERENCES public.instruments(id),
  question_code text NOT NULL,
  question_text text NOT NULL,
  dimension text NULL,
  question_order integer NOT NULL,
  is_reverse_scored boolean NOT NULL DEFAULT false,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, instrument_id),
  UNIQUE (instrument_id, question_code),
  UNIQUE (instrument_id, question_order)
);

CREATE TABLE public.answer_options (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  instrument_id uuid NOT NULL REFERENCES public.instruments(id),
  option_label text NOT NULL,
  score_value numeric NOT NULL,
  option_order integer NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, instrument_id),
  UNIQUE (instrument_id, option_order)
);

CREATE TABLE public.assessment_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  respondent_id uuid NOT NULL UNIQUE REFERENCES public.respondents(id) ON DELETE CASCADE,
  instrument_id uuid NOT NULL REFERENCES public.instruments(id),
  gpa numeric NULL CHECK (gpa >= 0 AND gpa <= 4),
  status public.assessment_status NOT NULL DEFAULT 'DRAFT'::public.assessment_status,
  submitted_at timestamptz NULL,
  locked_at timestamptz NULL,
  submitted_by uuid NULL REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.assessment_answers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.assessment_submissions(id) ON DELETE CASCADE,
  question_id uuid NOT NULL,
  instrument_id uuid NOT NULL,
  answer_option_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (submission_id, question_id),
  FOREIGN KEY (question_id, instrument_id) REFERENCES public.questions(id, instrument_id),
  FOREIGN KEY (answer_option_id, instrument_id) REFERENCES public.answer_options(id, instrument_id)
);

CREATE TABLE public.courses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  study_program_id uuid NOT NULL,
  concentration_id uuid NOT NULL,
  cohort_year integer NOT NULL CHECK (cohort_year BETWEEN 2000 AND 2100),
  semester integer NOT NULL CHECK (semester BETWEEN 1 AND 4),
  course_name text NOT NULL,
  normalized_name text NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (id, study_program_id, concentration_id, cohort_year, semester),
  UNIQUE (study_program_id, concentration_id, cohort_year, semester, normalized_name)
);

CREATE TABLE public.attendance_semester_status (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
  semester integer NOT NULL CHECK (semester BETWEEN 1 AND 4),
  status public.attendance_status NOT NULL DEFAULT 'NOT_STARTED'::public.attendance_status,
  completed_at timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (respondent_id, semester)
);

CREATE TABLE public.attendance_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
  course_id uuid NOT NULL,
  study_program_id uuid NOT NULL,
  concentration_id uuid NOT NULL,
  cohort_year integer NOT NULL,
  semester integer NOT NULL CHECK (semester BETWEEN 1 AND 4),
  attendance_score numeric NOT NULL CHECK (attendance_score BETWEEN 0 AND 100),
  created_by uuid NULL REFERENCES public.profiles(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (respondent_id, course_id),
  FOREIGN KEY (course_id, study_program_id, concentration_id, cohort_year, semester)
    REFERENCES public.courses(id, study_program_id, concentration_id, cohort_year, semester)
);

CREATE TABLE public.fc_facts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  fact_code text NOT NULL UNIQUE,
  fact_name text NOT NULL,
  description text NOT NULL,
  fact_type text NOT NULL CHECK (fact_type IN ('INITIAL', 'DERIVED', 'GOAL')),
  source_variable text NULL,
  evidence_note text NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fc_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_code text NOT NULL UNIQUE,
  rule_name text NOT NULL,
  description text NOT NULL,
  priority_order integer NOT NULL DEFAULT 100,
  validation_status text NOT NULL DEFAULT 'DRAFT',
  kb_version text NOT NULL DEFAULT 'v1.0-sim',
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fc_rule_conditions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_id uuid NOT NULL REFERENCES public.fc_rules(id),
  fact_id uuid NOT NULL REFERENCES public.fc_facts(id),
  condition_order integer NOT NULL DEFAULT 1,
  UNIQUE (rule_id, fact_id)
);

CREATE TABLE public.fc_rule_conclusions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rule_id uuid NOT NULL REFERENCES public.fc_rules(id),
  fact_id uuid NOT NULL REFERENCES public.fc_facts(id),
  UNIQUE (rule_id, fact_id)
);

CREATE TABLE public.fc_recommendations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  recommendation_code text NOT NULL UNIQUE,
  title text NOT NULL,
  category text NOT NULL,
  description text NOT NULL,
  action_steps jsonb NOT NULL DEFAULT '[]'::jsonb,
  trigger_fact_id uuid NULL REFERENCES public.fc_facts(id),
  priority_order integer NOT NULL DEFAULT 100,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fc_analysis_history (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
  analyzed_by uuid NULL REFERENCES public.profiles(id),
  result_status text NOT NULL,
  input_snapshot jsonb NOT NULL DEFAULT '{}'::jsonb,
  initial_facts jsonb NOT NULL DEFAULT '[]'::jsonb,
  derived_facts jsonb NOT NULL DEFAULT '[]'::jsonb,
  fired_rules jsonb NOT NULL DEFAULT '[]'::jsonb,
  recommendations_output jsonb NOT NULL DEFAULT '[]'::jsonb,
  kb_version text NOT NULL DEFAULT 'v1.0-sim',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.fc_consultation_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  analysis_id uuid NULL REFERENCES public.fc_analysis_history(id),
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
  advisor_id uuid NOT NULL REFERENCES public.profiles(id),
  consultation_date timestamptz NOT NULL DEFAULT now(),
  notes text NOT NULL,
  follow_up_status text NOT NULL DEFAULT 'SCHEDULED'
    CHECK (follow_up_status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 6. View Baseline (security_invoker = true)
CREATE VIEW public.v_respondent_research_data
WITH (security_invoker = true) AS
SELECT
  r.id AS respondent_id,
  r.respondent_code,
  r.full_name,
  r.nim,
  r.class_type,
  r.cohort_year,
  r.study_program_id,
  r.concentration_id,
  s.id AS assessment_submission_id,
  s.instrument_id,
  s.gpa,
  s.status AS assessment_status,
  coalesce(att.completed_semesters, 0::bigint) AS completed_semesters,
  CASE
    WHEN coalesce(att.completed_semesters, 0::bigint) = 4 THEN att.attendance_average
    ELSE NULL::numeric
  END AS attendance_average,
  CASE
    WHEN coalesce(att.completed_semesters, 0::bigint) = 4 THEN 'COMPLETE'::text
    WHEN coalesce(att.completed_semesters, 0::bigint) = 0 THEN 'NOT_STARTED'::text
    ELSE 'IN_PROGRESS'::text
  END AS attendance_completion_status
FROM public.respondents r
LEFT JOIN public.assessment_submissions s ON s.respondent_id = r.id
LEFT JOIN (
  SELECT
    attendance_semester_status.respondent_id,
    count(*) FILTER (WHERE attendance_semester_status.status = 'COMPLETE'::public.attendance_status) AS completed_semesters,
    (
      SELECT avg(ar.attendance_score)
      FROM public.attendance_records ar
      WHERE ar.respondent_id = attendance_semester_status.respondent_id
    ) AS attendance_average
  FROM public.attendance_semester_status
  GROUP BY attendance_semester_status.respondent_id
) att ON att.respondent_id = r.id;

-- 7. Trigger & Helper Functions Baseline
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', 'Interviewer'),
    'interviewer'
  );
  RETURN new;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = (SELECT auth.uid())
      AND role IN ('admin', 'interviewer')
  );
$$;

CREATE OR REPLACE FUNCTION public.lock_assessment_submission()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  new.updated_at = now();
  RETURN new;
END;
$$;

CREATE OR REPLACE FUNCTION public.validate_assessment_answer()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF tg_op = 'DELETE' THEN RETURN old; END IF;
  RETURN new;
END;
$$;

CREATE OR REPLACE FUNCTION public.validate_attendance_record()
RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
  v_program uuid;
  v_concentration uuid;
  v_cohort integer;
BEGIN
  SELECT study_program_id, concentration_id, cohort_year
  INTO v_program, v_concentration, v_cohort
  FROM public.respondents
  WHERE id = new.respondent_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Respondent not found.'; END IF;
  IF new.study_program_id <> v_program OR new.concentration_id <> v_concentration OR new.cohort_year <> v_cohort THEN
    RAISE EXCEPTION 'Attendance course grouping does not match respondent.';
  END IF;
  RETURN new;
END;
$$;

CREATE TRIGGER profiles_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER respondents_updated_at BEFORE UPDATE ON public.respondents FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER assessment_submissions_updated_at BEFORE UPDATE ON public.assessment_submissions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER lock_assessment_submission_trigger BEFORE UPDATE ON public.assessment_submissions FOR EACH ROW EXECUTE FUNCTION public.lock_assessment_submission();
CREATE TRIGGER validate_assessment_answer_trigger BEFORE INSERT OR UPDATE OR DELETE ON public.assessment_answers FOR EACH ROW EXECUTE FUNCTION public.validate_assessment_answer();
CREATE TRIGGER attendance_records_updated_at BEFORE UPDATE ON public.attendance_records FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER validate_attendance_record_trigger BEFORE INSERT OR UPDATE ON public.attendance_records FOR EACH ROW EXECUTE FUNCTION public.validate_attendance_record();

-- Legacy RPCs eksisting (2 buah - ACL anon + authenticated)
CREATE OR REPLACE FUNCTION public.lookup_student_tsukamoto_by_nim(p_nim text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE v_row record;
BEGIN
  SELECT * INTO v_row FROM public.v_respondent_research_data v WHERE lower(trim(v.nim)) = lower(trim(coalesce(p_nim, ''))) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('respondent_id', v_row.respondent_id, 'nim', v_row.nim, 'full_name', v_row.full_name, 'gpa', v_row.gpa);
END;
$$;

CREATE OR REPLACE FUNCTION public.lookup_student_fc_by_nim(p_nim text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE v_row record;
BEGIN
  SELECT * INTO v_row FROM public.v_respondent_research_data v WHERE lower(trim(v.nim)) = lower(trim(coalesce(p_nim, ''))) LIMIT 1;
  IF NOT FOUND THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('respondent_id', v_row.respondent_id, 'nim', v_row.nim, 'full_name', v_row.full_name, 'gpa', v_row.gpa);
END;
$$;

REVOKE ALL ON FUNCTION public.lookup_student_tsukamoto_by_nim(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.lookup_student_tsukamoto_by_nim(text) TO anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.lookup_student_fc_by_nim(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.lookup_student_fc_by_nim(text) TO anon, authenticated, service_role;

-- 8. Enable RLS + Old 36 Policies Baseline
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.concentrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.respondents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.instruments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.answer_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_semester_status ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_facts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rule_conditions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rule_conclusions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_recommendations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_analysis_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_consultation_records ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read own profile" ON public.profiles FOR SELECT TO authenticated USING ((id = (SELECT auth.uid())) OR public.is_staff());
CREATE POLICY "Staff can read study programs" ON public.study_programs FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage study programs" ON public.study_programs FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read concentrations" ON public.concentrations FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage concentrations" ON public.concentrations FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read respondents" ON public.respondents FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can insert respondents" ON public.respondents FOR INSERT TO authenticated WITH CHECK (public.is_staff());
CREATE POLICY "Staff can update respondents" ON public.respondents FOR UPDATE TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read instruments" ON public.instruments FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage instruments" ON public.instruments FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read questions" ON public.questions FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage questions" ON public.questions FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read answer options" ON public.answer_options FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage answer options" ON public.answer_options FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read assessment submissions" ON public.assessment_submissions FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can insert assessment submissions" ON public.assessment_submissions FOR INSERT TO authenticated WITH CHECK (public.is_staff());
CREATE POLICY "Staff can update assessment submissions" ON public.assessment_submissions FOR UPDATE TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read assessment answers" ON public.assessment_answers FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can insert assessment answers" ON public.assessment_answers FOR INSERT TO authenticated WITH CHECK (public.is_staff());
CREATE POLICY "Staff can update assessment answers" ON public.assessment_answers FOR UPDATE TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can delete assessment answers" ON public.assessment_answers FOR DELETE TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can read courses" ON public.courses FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage courses" ON public.courses FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read attendance status" ON public.attendance_semester_status FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can manage attendance status" ON public.attendance_semester_status FOR ALL TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "Staff can read attendance records" ON public.attendance_records FOR SELECT TO authenticated USING (public.is_staff());
CREATE POLICY "Staff can insert attendance records" ON public.attendance_records FOR INSERT TO authenticated WITH CHECK (public.is_staff());
CREATE POLICY "Staff can update attendance records" ON public.attendance_records FOR UPDATE TO authenticated USING (public.is_staff()) WITH CHECK (public.is_staff());
CREATE POLICY "fc_facts_staff_read" ON public.fc_facts FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_rules_staff_read" ON public.fc_rules FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_rule_conditions_staff_read" ON public.fc_rule_conditions FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_rule_conclusions_staff_read" ON public.fc_rule_conclusions FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_recommendations_staff_read" ON public.fc_recommendations FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_analysis_history_staff_read" ON public.fc_analysis_history FOR SELECT TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_analysis_history_staff_insert" ON public.fc_analysis_history FOR INSERT TO authenticated WITH CHECK (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));
CREATE POLICY "fc_consultation_records_staff_all" ON public.fc_consultation_records FOR ALL TO authenticated USING (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid())) WITH CHECK (EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid()));

-- 9. Seed Sampel Data Baseline (5 Admin + 3 Responden + Master + FC)
INSERT INTO auth.users (id, email, email_confirmed_at, raw_user_meta_data) VALUES
  ('ec058553-cac5-4c0d-947a-dd08dba1cf2e', 'denydermawan369@gmail.com', now(), '{"full_name":"Interviewer"}'),
  ('5ff67347-4231-44f7-a896-2030feac6200', '1124160211@global.ac.id', now(), '{"full_name":"Interviewer"}'),
  ('61797a03-b64b-4d29-ab7d-aecc604d0e3a', '1124160098@global.ac.id', now(), '{"full_name":"Interviewer"}'),
  ('88480e95-0ed3-4c23-9fd4-54d3aefa8348', '1122140142@global.ac.id', now(), '{"full_name":"Interviewer"}'),
  ('74f160c6-3768-41d4-98f0-e7fab4e4a8c0', '1224160127@global.ac.id', now(), '{"full_name":"Interviewer"}');

UPDATE public.profiles SET role = 'admin'::public.user_role;

INSERT INTO public.study_programs (id, name) VALUES
  ('9de08ec6-07f3-46bb-8a1a-891f14fcd343', 'Teknik Informatika');

INSERT INTO public.concentrations (id, study_program_id, name) VALUES
  ('47502d23-1cdb-466e-be79-c8ef8ec937d5', '9de08ec6-07f3-46bb-8a1a-891f14fcd343', 'Software Engineer'),
  ('47502d23-1cdb-466e-be79-c8ef8ec937d6', '9de08ec6-07f3-46bb-8a1a-891f14fcd343', 'Data Science');

INSERT INTO public.respondents (id, respondent_code, full_name, nim, class_type, study_program_id, concentration_id, cohort_year, consent_obtained, created_by) VALUES
  ('52826568-fbf9-454c-9735-cb780e81dccb', 'RSP-2026-3514432', 'Aditiya Surya Putra', '1124160148', 'Malam', '9de08ec6-07f3-46bb-8a1a-891f14fcd343', '47502d23-1cdb-466e-be79-c8ef8ec937d5', 2024, true, 'ec058553-cac5-4c0d-947a-dd08dba1cf2e'),
  ('62826568-fbf9-454c-9735-cb780e81dccc', 'RSP-2026-3514433', 'Shinta Ika Puteri Kurniawan', '1124160149', 'Shift', '9de08ec6-07f3-46bb-8a1a-891f14fcd343', '47502d23-1cdb-466e-be79-c8ef8ec937d5', 2024, true, 'ec058553-cac5-4c0d-947a-dd08dba1cf2e'),
  ('72826568-fbf9-454c-9735-cb780e81dccd', 'RSP-2026-3514434', 'Budi Santoso', '1124160150', 'Reguler', '9de08ec6-07f3-46bb-8a1a-891f14fcd343', '47502d23-1cdb-466e-be79-c8ef8ec937d6', 2024, true, 'ec058553-cac5-4c0d-947a-dd08dba1cf2e');

INSERT INTO public.instruments (id, name, version, is_active) VALUES
  ('77275344-53e9-4e95-97d6-1515e55d762e', 'TIASS Modified', 'v1', true);

INSERT INTO public.assessment_submissions (id, respondent_id, instrument_id, gpa, status, submitted_by) VALUES
  ('9cc8c0b8-0250-466a-93dc-1a88f2a9c619', '52826568-fbf9-454c-9735-cb780e81dccb', '77275344-53e9-4e95-97d6-1515e55d762e', 2.75, 'LOCKED', 'ec058553-cac5-4c0d-947a-dd08dba1cf2e');

INSERT INTO public.fc_facts (fact_code, fact_name, description, fact_type) VALUES
  ('F01', 'IPK Rendah', 'Indeks prestasi rendah', 'INITIAL');

INSERT INTO public.fc_rules (rule_code, rule_name, description) VALUES
  ('R01', 'Aturan Awal', 'Aturan uji KB internal');

INSERT INTO public.fc_analysis_history (id, respondent_id, analyzed_by, result_status) VALUES
  ('88888888-1111-4111-8111-111111111111', '52826568-fbf9-454c-9735-cb780e81dccb', 'ec058553-cac5-4c0d-947a-dd08dba1cf2e', 'complete');
