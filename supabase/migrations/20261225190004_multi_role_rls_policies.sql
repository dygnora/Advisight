-- ============================================================================
-- Migration 0004: Multi-Role Row Level Security Policies
-- ============================================================================
-- Tujuan:
--   Menerapkan pembatasan akses backend (RLS) untuk 3 role resmi Advisight
--   ('admin', 'advisor', 'student') di seluruh tabel publik & view terkait:
--   - Menghapus seluruh policy lama berbasis is_staff() / EXISTS(profiles).
--   - Admin: akses penuh pengelolaan akun, penugasan, KB FC, dan data AkademikQ.
--   - Dosen PA: hanya membaca mahasiswa bimbingan aktif (wajib APPROVED +
--     email verified), profil sendiri, & konsultasi miliknya (SELECT only).
--   - Mahasiswa: hanya membaca profil & data akademik + hasil analisis sendiri
--     (1:1 via student_accounts); dilarang keras membaca KB internal FC,
--     penugasan PA, maupun data mahasiswa lain.
--   - Legacy 'interviewer' & role tak dikenal: ditolak menyeluruh (fail-closed).
-- Objek Database yang Terdampak:
--   - RLS POLICIES pada 22 tabel public (19 eksisting + 3 baru)
--   - VIEW ALTER OPTIONS: public.v_respondent_research_data (security_invoker=true)
-- Ketergantungan:
--   - Migration 0001, 0002, dan 0003.
-- Dampak Terhadap Data Lama:
--   - ZERO DATA LOSS. Tidak mengubah isi tabel maupun view v_respondent_research_data.
--   - 5 akun Admin eksisting tetap memiliki akses penuh di Advisight & AkademikQ.
-- Risiko:
--   - Perubahan atomik mengganti 34+ policy; kegagalan salah satu DROP/CREATE
--     me-rollback transaksi file ini tanpa menyisakan state setengah jadi.
-- Cara Memverifikasi Hasil:
--   - Jalankan test matrix JWT Admin, PA A, PA B, PA Pending, Mahasiswa A,
--     Mahasiswa B, dan anon pada suite supabase/tests/rls_and_workflow_verification.sql.
-- Catatan Rollback Non-Destruktif:
--   - Pulihkan definisi policy lama dari baseline snapshot apabila dibutuhkan
--     selama fase validasi staging.
-- ============================================================================

-- Pastikan seluruh 22 tabel memiliki RLS aktif dan view tetap security_invoker
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.advisors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.advisor_student_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.respondents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_semester_status ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.concentrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.instruments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.answer_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_facts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rule_conditions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_rule_conclusions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_recommendations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_analysis_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fc_consultation_records ENABLE ROW LEVEL SECURITY;

ALTER VIEW public.v_respondent_research_data SET (security_invoker = true);

-- ----------------------------------------------------------------------------
-- 1. PROFILES
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Users can read own profile" ON public.profiles;
DROP POLICY IF EXISTS "profiles_select_own_or_admin" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update_own_or_admin" ON public.profiles;

CREATE POLICY "profiles_select_own_or_admin"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (id = (SELECT auth.uid()) OR public.is_admin());

CREATE POLICY "profiles_update_own_or_admin"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (id = (SELECT auth.uid()) OR public.is_admin())
  WITH CHECK (id = (SELECT auth.uid()) OR public.is_admin());

-- ----------------------------------------------------------------------------
-- 2. ADVISORS, STUDENT_ACCOUNTS, ADVISOR_STUDENT_ASSIGNMENTS (Write via RPC/EF only)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "advisors_select_own_or_admin" ON public.advisors;
CREATE POLICY "advisors_select_own_or_admin"
  ON public.advisors FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()) OR public.is_admin());

DROP POLICY IF EXISTS "student_accounts_select_own_or_admin" ON public.student_accounts;
CREATE POLICY "student_accounts_select_own_or_admin"
  ON public.student_accounts FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()) OR public.is_admin());

DROP POLICY IF EXISTS "assignments_select_admin_or_approved_advisor" ON public.advisor_student_assignments;
CREATE POLICY "assignments_select_admin_or_approved_advisor"
  ON public.advisor_student_assignments FOR SELECT
  TO authenticated
  USING (
    public.is_admin()
    OR (
      public.is_approved_advisor()
      AND advisor_id = (SELECT auth.uid())
    )
  );

-- ----------------------------------------------------------------------------
-- 3. DATA AKADEMIK RESPONDEN (Admin penuh, PA bimbingan aktif, Mahasiswa sendiri)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "Staff can read respondents" ON public.respondents;
DROP POLICY IF EXISTS "Staff can insert respondents" ON public.respondents;
DROP POLICY IF EXISTS "Staff can update respondents" ON public.respondents;
DROP POLICY IF EXISTS "respondents_select_scoped" ON public.respondents;
DROP POLICY IF EXISTS "respondents_insert_admin" ON public.respondents;
DROP POLICY IF EXISTS "respondents_update_admin" ON public.respondents;
DROP POLICY IF EXISTS "respondents_delete_admin" ON public.respondents;

CREATE POLICY "respondents_select_scoped"
  ON public.respondents FOR SELECT
  TO authenticated
  USING (public.can_access_respondent(id));

CREATE POLICY "respondents_insert_admin"
  ON public.respondents FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "respondents_update_admin"
  ON public.respondents FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "respondents_delete_admin"
  ON public.respondents FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- assessment_submissions
DROP POLICY IF EXISTS "Staff can read assessment submissions" ON public.assessment_submissions;
DROP POLICY IF EXISTS "Staff can insert assessment submissions" ON public.assessment_submissions;
DROP POLICY IF EXISTS "Staff can update assessment submissions" ON public.assessment_submissions;
DROP POLICY IF EXISTS "assessment_submissions_select_scoped" ON public.assessment_submissions;
DROP POLICY IF EXISTS "assessment_submissions_insert_admin" ON public.assessment_submissions;
DROP POLICY IF EXISTS "assessment_submissions_update_admin" ON public.assessment_submissions;
DROP POLICY IF EXISTS "assessment_submissions_delete_admin" ON public.assessment_submissions;

CREATE POLICY "assessment_submissions_select_scoped"
  ON public.assessment_submissions FOR SELECT
  TO authenticated
  USING (public.can_access_respondent(respondent_id));

CREATE POLICY "assessment_submissions_insert_admin"
  ON public.assessment_submissions FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "assessment_submissions_update_admin"
  ON public.assessment_submissions FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "assessment_submissions_delete_admin"
  ON public.assessment_submissions FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- assessment_answers
DROP POLICY IF EXISTS "Staff can read assessment answers" ON public.assessment_answers;
DROP POLICY IF EXISTS "Staff can insert assessment answers" ON public.assessment_answers;
DROP POLICY IF EXISTS "Staff can update assessment answers" ON public.assessment_answers;
DROP POLICY IF EXISTS "Staff can delete assessment answers" ON public.assessment_answers;
DROP POLICY IF EXISTS "assessment_answers_select_scoped" ON public.assessment_answers;
DROP POLICY IF EXISTS "assessment_answers_insert_admin" ON public.assessment_answers;
DROP POLICY IF EXISTS "assessment_answers_update_admin" ON public.assessment_answers;
DROP POLICY IF EXISTS "assessment_answers_delete_admin" ON public.assessment_answers;

CREATE POLICY "assessment_answers_select_scoped"
  ON public.assessment_answers FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.assessment_submissions s
      WHERE s.id = submission_id
        AND public.can_access_respondent(s.respondent_id)
    )
  );

CREATE POLICY "assessment_answers_insert_admin"
  ON public.assessment_answers FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "assessment_answers_update_admin"
  ON public.assessment_answers FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "assessment_answers_delete_admin"
  ON public.assessment_answers FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- attendance_records
DROP POLICY IF EXISTS "Staff can read attendance records" ON public.attendance_records;
DROP POLICY IF EXISTS "Staff can insert attendance records" ON public.attendance_records;
DROP POLICY IF EXISTS "Staff can update attendance records" ON public.attendance_records;
DROP POLICY IF EXISTS "attendance_records_select_scoped" ON public.attendance_records;
DROP POLICY IF EXISTS "attendance_records_insert_admin" ON public.attendance_records;
DROP POLICY IF EXISTS "attendance_records_update_admin" ON public.attendance_records;
DROP POLICY IF EXISTS "attendance_records_delete_admin" ON public.attendance_records;

CREATE POLICY "attendance_records_select_scoped"
  ON public.attendance_records FOR SELECT
  TO authenticated
  USING (public.can_access_respondent(respondent_id));

CREATE POLICY "attendance_records_insert_admin"
  ON public.attendance_records FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "attendance_records_update_admin"
  ON public.attendance_records FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "attendance_records_delete_admin"
  ON public.attendance_records FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- attendance_semester_status
DROP POLICY IF EXISTS "Staff can read attendance status" ON public.attendance_semester_status;
DROP POLICY IF EXISTS "Staff can manage attendance status" ON public.attendance_semester_status;
DROP POLICY IF EXISTS "attendance_semester_status_select_scoped" ON public.attendance_semester_status;
DROP POLICY IF EXISTS "attendance_semester_status_insert_admin" ON public.attendance_semester_status;
DROP POLICY IF EXISTS "attendance_semester_status_update_admin" ON public.attendance_semester_status;
DROP POLICY IF EXISTS "attendance_semester_status_delete_admin" ON public.attendance_semester_status;

CREATE POLICY "attendance_semester_status_select_scoped"
  ON public.attendance_semester_status FOR SELECT
  TO authenticated
  USING (public.can_access_respondent(respondent_id));

CREATE POLICY "attendance_semester_status_insert_admin"
  ON public.attendance_semester_status FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "attendance_semester_status_update_admin"
  ON public.attendance_semester_status FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "attendance_semester_status_delete_admin"
  ON public.attendance_semester_status FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 4. MASTER DATA AKADEMIK & INSTRUMEN (Read: 3 role aktif; Write: Admin saja)
-- ----------------------------------------------------------------------------
-- study_programs
DROP POLICY IF EXISTS "Staff can read study programs" ON public.study_programs;
DROP POLICY IF EXISTS "Staff can manage study programs" ON public.study_programs;
DROP POLICY IF EXISTS "study_programs_select_active_roles" ON public.study_programs;
DROP POLICY IF EXISTS "study_programs_insert_admin" ON public.study_programs;
DROP POLICY IF EXISTS "study_programs_update_admin" ON public.study_programs;
DROP POLICY IF EXISTS "study_programs_delete_admin" ON public.study_programs;

CREATE POLICY "study_programs_select_active_roles"
  ON public.study_programs FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "study_programs_insert_admin"
  ON public.study_programs FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "study_programs_update_admin"
  ON public.study_programs FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "study_programs_delete_admin"
  ON public.study_programs FOR DELETE
  TO authenticated USING (public.is_admin());

-- concentrations
DROP POLICY IF EXISTS "Staff can read concentrations" ON public.concentrations;
DROP POLICY IF EXISTS "Staff can manage concentrations" ON public.concentrations;
DROP POLICY IF EXISTS "concentrations_select_active_roles" ON public.concentrations;
DROP POLICY IF EXISTS "concentrations_insert_admin" ON public.concentrations;
DROP POLICY IF EXISTS "concentrations_update_admin" ON public.concentrations;
DROP POLICY IF EXISTS "concentrations_delete_admin" ON public.concentrations;

CREATE POLICY "concentrations_select_active_roles"
  ON public.concentrations FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "concentrations_insert_admin"
  ON public.concentrations FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "concentrations_update_admin"
  ON public.concentrations FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "concentrations_delete_admin"
  ON public.concentrations FOR DELETE
  TO authenticated USING (public.is_admin());

-- courses
DROP POLICY IF EXISTS "Staff can read courses" ON public.courses;
DROP POLICY IF EXISTS "Staff can manage courses" ON public.courses;
DROP POLICY IF EXISTS "courses_select_active_roles" ON public.courses;
DROP POLICY IF EXISTS "courses_insert_admin" ON public.courses;
DROP POLICY IF EXISTS "courses_update_admin" ON public.courses;
DROP POLICY IF EXISTS "courses_delete_admin" ON public.courses;

CREATE POLICY "courses_select_active_roles"
  ON public.courses FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "courses_insert_admin"
  ON public.courses FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "courses_update_admin"
  ON public.courses FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "courses_delete_admin"
  ON public.courses FOR DELETE
  TO authenticated USING (public.is_admin());

-- instruments
DROP POLICY IF EXISTS "Staff can read instruments" ON public.instruments;
DROP POLICY IF EXISTS "Staff can manage instruments" ON public.instruments;
DROP POLICY IF EXISTS "instruments_select_active_roles" ON public.instruments;
DROP POLICY IF EXISTS "instruments_insert_admin" ON public.instruments;
DROP POLICY IF EXISTS "instruments_update_admin" ON public.instruments;
DROP POLICY IF EXISTS "instruments_delete_admin" ON public.instruments;

CREATE POLICY "instruments_select_active_roles"
  ON public.instruments FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "instruments_insert_admin"
  ON public.instruments FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "instruments_update_admin"
  ON public.instruments FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "instruments_delete_admin"
  ON public.instruments FOR DELETE
  TO authenticated USING (public.is_admin());

-- questions
DROP POLICY IF EXISTS "Staff can read questions" ON public.questions;
DROP POLICY IF EXISTS "Staff can manage questions" ON public.questions;
DROP POLICY IF EXISTS "questions_select_active_roles" ON public.questions;
DROP POLICY IF EXISTS "questions_insert_admin" ON public.questions;
DROP POLICY IF EXISTS "questions_update_admin" ON public.questions;
DROP POLICY IF EXISTS "questions_delete_admin" ON public.questions;

CREATE POLICY "questions_select_active_roles"
  ON public.questions FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "questions_insert_admin"
  ON public.questions FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "questions_update_admin"
  ON public.questions FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "questions_delete_admin"
  ON public.questions FOR DELETE
  TO authenticated USING (public.is_admin());

-- answer_options
DROP POLICY IF EXISTS "Staff can read answer options" ON public.answer_options;
DROP POLICY IF EXISTS "Staff can manage answer options" ON public.answer_options;
DROP POLICY IF EXISTS "answer_options_select_active_roles" ON public.answer_options;
DROP POLICY IF EXISTS "answer_options_insert_admin" ON public.answer_options;
DROP POLICY IF EXISTS "answer_options_update_admin" ON public.answer_options;
DROP POLICY IF EXISTS "answer_options_delete_admin" ON public.answer_options;

CREATE POLICY "answer_options_select_active_roles"
  ON public.answer_options FOR SELECT
  TO authenticated
  USING (public.is_admin() OR public.is_approved_advisor() OR public.is_linked_active_student());

CREATE POLICY "answer_options_insert_admin"
  ON public.answer_options FOR INSERT
  TO authenticated WITH CHECK (public.is_admin());

CREATE POLICY "answer_options_update_admin"
  ON public.answer_options FOR UPDATE
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

CREATE POLICY "answer_options_delete_admin"
  ON public.answer_options FOR DELETE
  TO authenticated USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 5. FORWARD CHAINING KNOWLEDGE BASE (ADMIN ONLY - Mahasiswa & PA diblokir)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "fc_facts_staff_read" ON public.fc_facts;
DROP POLICY IF EXISTS "fc_facts_admin_all" ON public.fc_facts;
CREATE POLICY "fc_facts_admin_all"
  ON public.fc_facts FOR ALL
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "fc_rules_staff_read" ON public.fc_rules;
DROP POLICY IF EXISTS "fc_rules_admin_all" ON public.fc_rules;
CREATE POLICY "fc_rules_admin_all"
  ON public.fc_rules FOR ALL
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "fc_rule_conditions_staff_read" ON public.fc_rule_conditions;
DROP POLICY IF EXISTS "fc_rule_conditions_admin_all" ON public.fc_rule_conditions;
CREATE POLICY "fc_rule_conditions_admin_all"
  ON public.fc_rule_conditions FOR ALL
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "fc_rule_conclusions_staff_read" ON public.fc_rule_conclusions;
DROP POLICY IF EXISTS "fc_rule_conclusions_admin_all" ON public.fc_rule_conclusions;
CREATE POLICY "fc_rule_conclusions_admin_all"
  ON public.fc_rule_conclusions FOR ALL
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "fc_recommendations_staff_read" ON public.fc_recommendations;
DROP POLICY IF EXISTS "fc_recommendations_admin_all" ON public.fc_recommendations;
CREATE POLICY "fc_recommendations_admin_all"
  ON public.fc_recommendations FOR ALL
  TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

-- ----------------------------------------------------------------------------
-- 6. FC ANALYSIS HISTORY & CONSULTATION RECORDS (Operasi dipisah eksplisit)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "fc_analysis_history_staff_read" ON public.fc_analysis_history;
DROP POLICY IF EXISTS "fc_analysis_history_staff_insert" ON public.fc_analysis_history;
DROP POLICY IF EXISTS "fc_analysis_history_select_scoped" ON public.fc_analysis_history;
DROP POLICY IF EXISTS "fc_analysis_history_insert_admin" ON public.fc_analysis_history;
DROP POLICY IF EXISTS "fc_analysis_history_update_admin" ON public.fc_analysis_history;
DROP POLICY IF EXISTS "fc_analysis_history_delete_admin" ON public.fc_analysis_history;

CREATE POLICY "fc_analysis_history_select_scoped"
  ON public.fc_analysis_history FOR SELECT
  TO authenticated
  USING (public.can_access_respondent(respondent_id));

CREATE POLICY "fc_analysis_history_insert_admin"
  ON public.fc_analysis_history FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "fc_analysis_history_update_admin"
  ON public.fc_analysis_history FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "fc_analysis_history_delete_admin"
  ON public.fc_analysis_history FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- fc_consultation_records: Hapus policy ALL; pisah SELECT/INSERT/UPDATE/DELETE
DROP POLICY IF EXISTS "fc_consultation_records_staff_all" ON public.fc_consultation_records;
DROP POLICY IF EXISTS "fc_consultation_records_select_scoped" ON public.fc_consultation_records;
DROP POLICY IF EXISTS "fc_consultation_records_insert_admin" ON public.fc_consultation_records;
DROP POLICY IF EXISTS "fc_consultation_records_update_admin" ON public.fc_consultation_records;
DROP POLICY IF EXISTS "fc_consultation_records_delete_admin" ON public.fc_consultation_records;

CREATE POLICY "fc_consultation_records_select_scoped"
  ON public.fc_consultation_records FOR SELECT
  TO authenticated
  USING (
    public.is_admin()
    OR (
      public.is_approved_advisor()
      AND advisor_id = (SELECT auth.uid())
      AND public.can_access_respondent(respondent_id)
    )
  );

CREATE POLICY "fc_consultation_records_insert_admin"
  ON public.fc_consultation_records FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE POLICY "fc_consultation_records_update_admin"
  ON public.fc_consultation_records FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

CREATE POLICY "fc_consultation_records_delete_admin"
  ON public.fc_consultation_records FOR DELETE
  TO authenticated
  USING (public.is_admin());
