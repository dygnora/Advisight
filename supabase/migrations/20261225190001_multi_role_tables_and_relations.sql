-- ============================================================================
-- Migration 0001: Multi-Role Tables and Relations (Additive Only)
-- ============================================================================
-- Tujuan:
--   Menambahkan tipe status persetujuan PA serta tiga tabel aditif multi-role:
--   1. public.advisors
--   2. public.student_accounts (penghubung 1:1 akun auth <-> respondents)
--   3. public.advisor_student_assignments (penugasan PA fleksibel per mahasiswa)
-- Objek Database yang Terdampak:
--   - TYPE   public.advisor_approval_status
--   - TABLE  public.advisors
--   - TABLE  public.student_accounts
--   - TABLE  public.advisor_student_assignments
--   - INDEX  idx_advisors_approval_status, uq_student_accounts_respondent_id,
--            idx_student_accounts_is_active, uq_active_assignment_per_student,
--            idx_assignments_advisor_active, idx_assignments_respondent_history
--   - TRIGGER advisors_updated_at, student_accounts_updated_at,
--             advisor_student_assignments_updated_at
-- Ketergantungan:
--   - Membutuhkan tabel eksisting public.profiles(id), public.respondents(id),
--     dan function eksisting public.set_updated_at().
-- Dampak Terhadap Data Lama:
--   - ZERO DATA LOSS / ADDITIVE ONLY. Tidak menyentuh 19 tabel eksisting,
--     tidak mengubah 50 responden, 5 akun Admin, maupun view/RPC legacy.
-- Risiko:
--   - Sangat rendah pada skema lama karena seluruh tabel baru terpisah secara aditif.
--   - Sebelum migration 0004 & 0006 dijalankan, RLS diaktifkan langsung (deny-all)
--     agar tabel baru tidak pernah terbuka sebelum policy aktif.
-- Cara Memverifikasi Hasil:
--   - Pastikan 3 tabel baru eksis dengan relrowsecurity = true.
--   - Uji INSERT duplikat respondent_id pada student_accounts -> gagal UNIQUE.
--   - Uji INSERT 2 baris is_active = true untuk respondent_id sama -> gagal UNIQUE.
-- Catatan Rollback Non-Destruktif:
--   - Gunakan pencabutan privilege / disable RPC jika fitur perlu dinonaktifkan;
--     JANGAN melakukan DROP TABLE tanpa arsip data & persetujuan eksplisit.
-- ============================================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_type t
    JOIN pg_namespace n ON n.oid = t.typnamespace
    WHERE n.nspname = 'public'
      AND t.typname = 'advisor_approval_status'
  ) THEN
    CREATE TYPE public.advisor_approval_status AS ENUM (
      'PENDING',
      'APPROVED',
      'REJECTED',
      'SUSPENDED'
    );
  END IF;
END
$$;

CREATE TABLE IF NOT EXISTS public.advisors (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  approval_status public.advisor_approval_status NOT NULL DEFAULT 'PENDING'::public.advisor_approval_status,
  identity_note text NULL,
  rejection_reason text NULL,
  rejection_history jsonb NOT NULL DEFAULT '[]'::jsonb,
  resubmitted_at timestamptz NULL,
  reviewed_by uuid NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  reviewed_at timestamptz NULL,
  approved_at timestamptz NULL,
  suspended_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT chk_advisors_rejection_reason
    CHECK (
      approval_status <> 'REJECTED'::public.advisor_approval_status
      OR length(trim(coalesce(rejection_reason, ''))) >= 3
    )
);

COMMENT ON TABLE public.advisors IS
  'Profil status persetujuan dan verifikasi identitas Dosen PA Advisight (multi-role FASE 4).';

CREATE INDEX IF NOT EXISTS idx_advisors_approval_status
  ON public.advisors (approval_status, created_at DESC);

CREATE TABLE IF NOT EXISTS public.student_accounts (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE RESTRICT,
  is_active boolean NOT NULL DEFAULT true,
  linked_by uuid NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  linked_at timestamptz NOT NULL DEFAULT now(),
  deactivated_by uuid NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  deactivated_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_student_accounts_respondent_id UNIQUE (respondent_id),
  CONSTRAINT chk_student_accounts_deactivation
    CHECK (
      (is_active = true AND deactivated_at IS NULL)
      OR (is_active = false AND deactivated_at IS NOT NULL)
    )
);

COMMENT ON TABLE public.student_accounts IS
  'Pemetaan ketat 1:1 antara akun auth Mahasiswa (profiles.id) dan responden AkademikQ (respondents.id).';

CREATE INDEX IF NOT EXISTS idx_student_accounts_is_active
  ON public.student_accounts (is_active, respondent_id);

CREATE TABLE IF NOT EXISTS public.advisor_student_assignments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  advisor_id uuid NOT NULL REFERENCES public.advisors(user_id) ON DELETE RESTRICT,
  respondent_id uuid NOT NULL REFERENCES public.respondents(id) ON DELETE RESTRICT,
  is_active boolean NOT NULL DEFAULT true,
  assigned_by uuid NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  ended_by uuid NULL REFERENCES public.profiles(id) ON DELETE SET NULL,
  ended_at timestamptz NULL,
  assignment_note text NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT chk_assignment_active_ended_consistency
    CHECK (
      (is_active = true AND ended_at IS NULL)
      OR (is_active = false AND ended_at IS NOT NULL)
    ),
  CONSTRAINT chk_assignment_ended_after_assigned
    CHECK (ended_at IS NULL OR ended_at >= assigned_at)
);

COMMENT ON TABLE public.advisor_student_assignments IS
  'Penugasan fleksibel Dosen PA per mahasiswa (mendukung multi-kelas per PA & histori lengkap).';

CREATE UNIQUE INDEX IF NOT EXISTS uq_active_assignment_per_student
  ON public.advisor_student_assignments (respondent_id)
  WHERE (is_active = true);

CREATE INDEX IF NOT EXISTS idx_assignments_advisor_active
  ON public.advisor_student_assignments (advisor_id, is_active, assigned_at DESC);

CREATE INDEX IF NOT EXISTS idx_assignments_respondent_history
  ON public.advisor_student_assignments (respondent_id, assigned_at DESC);

-- Enable RLS immediately (fail-closed until policies are attached in Migration 0004)
ALTER TABLE public.advisors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.advisor_student_assignments ENABLE ROW LEVEL SECURITY;

DROP TRIGGER IF EXISTS advisors_updated_at ON public.advisors;
CREATE TRIGGER advisors_updated_at
  BEFORE UPDATE ON public.advisors
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS student_accounts_updated_at ON public.student_accounts;
CREATE TRIGGER student_accounts_updated_at
  BEFORE UPDATE ON public.student_accounts
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS advisor_student_assignments_updated_at ON public.advisor_student_assignments;
CREATE TRIGGER advisor_student_assignments_updated_at
  BEFORE UPDATE ON public.advisor_student_assignments
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
