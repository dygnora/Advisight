-- ============================================================================
-- Migration 0007: NIM-Based Student Auth Columns, Brute-Force Guard & Status RPC
-- ============================================================================
-- Tujuan:
--   1. Menambahkan kolom login_nim (text UNIQUE untuk menjaga angka nol di depan),
--      initial_password_change_recommended (boolean DEFAULT true), dan
--      password_changed_at (timestamptz) pada public.student_accounts.
--   2. Menambahkan tabel rate-limiting server-side public.auth_login_attempts
--      (khusus service_role) untuk perlindungan brute-force login NIM.
--   3. Memperbarui output public.admin_list_student_accounts() agar mengembalikan
--      login_nim serta status perubahan password pertama tanpa membocorkan email
--      internal Supabase Auth.
-- Objek Database yang Terdampak:
--   - TABLE public.student_accounts (+login_nim, +initial_password_change_recommended,
--     +password_changed_at, +uq_student_accounts_login_nim, +chk_student_accounts_password_changed_consistency)
--   - TABLE public.auth_login_attempts (server-side rate limiter, RLS deny-all untuk client)
--   - FUNCTION public.admin_list_student_accounts()
-- Ketergantungan:
--   - Migration 0001..0006 sudah terpasang.
-- Dampak Terhadap Data Lama:
--   - ADDITIVE ONLY. Data respondents & 5 akun Admin eksisting tetap utuh.
--   - Baris student_accounts yang mungkin sudah ada tetap dibackfill login_nim-nya
--     dari respondents.nim secara aman sebelum constraint NOT NULL & UNIQUE diterapkan.
-- Risiko:
--   - Rendah. Mahasiswa tetap terisolasi (SELECT saja via RLS pada student_accounts;
--     REVOKE INSERT/UPDATE/DELETE tetap mencegah manipulasi status pengingat dari client).
-- Cara Memverifikasi Hasil:
--   - Mahasiswa mencoba UPDATE student_accounts SET initial_password_change_recommended = false -> 42501.
--   - Duplicate login_nim pada student_accounts ditolak constraint UNIQUE.
--   - Leading zero NIM (mis. '012416001') tersimpan utuh sebagai text.
-- Catatan Rollback Non-Destruktif:
--   - Jangan DROP student_accounts; cukup REVOKE/disable Edge Function baru bila
--     ingin menonaktifkan sementara fitur aktivasi atau login NIM.
-- ============================================================================

-- 1. Tambah kolom NIM login dan status pengingat password pertama pada student_accounts
ALTER TABLE public.student_accounts
  ADD COLUMN IF NOT EXISTS login_nim text,
  ADD COLUMN IF NOT EXISTS initial_password_change_recommended boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS password_changed_at timestamptz NULL;

-- Backfill aman bila sudah ada baris student_accounts di lingkungan staging
UPDATE public.student_accounts sa
SET login_nim = trim(r.nim)
FROM public.respondents r
WHERE r.id = sa.respondent_id
  AND sa.login_nim IS NULL;

ALTER TABLE public.student_accounts
  ALTER COLUMN login_nim SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'student_accounts'
      AND c.conname = 'uq_student_accounts_login_nim'
  ) THEN
    ALTER TABLE public.student_accounts
      ADD CONSTRAINT uq_student_accounts_login_nim UNIQUE (login_nim);
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint c
    JOIN pg_class t ON t.oid = c.conrelid
    JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public'
      AND t.relname = 'student_accounts'
      AND c.conname = 'chk_student_accounts_password_changed_consistency'
  ) THEN
    ALTER TABLE public.student_accounts
      ADD CONSTRAINT chk_student_accounts_password_changed_consistency
      CHECK (
        initial_password_change_recommended = true
        OR password_changed_at IS NOT NULL
      );
  END IF;
END
$$;

-- Tegaskan ulang penguncian client write pada student_accounts
REVOKE INSERT, UPDATE, DELETE ON public.student_accounts FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.student_accounts TO authenticated;
GRANT ALL ON public.student_accounts TO service_role;

-- 2. Tabel rate limiting / perlindungan brute-force untuk Edge Function student-nim-login
CREATE TABLE IF NOT EXISTS public.auth_login_attempts (
  attempt_key text PRIMARY KEY,
  failed_count integer NOT NULL DEFAULT 0 CHECK (failed_count >= 0),
  window_started_at timestamptz NOT NULL DEFAULT now(),
  locked_until timestamptz NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.auth_login_attempts ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.auth_login_attempts FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.auth_login_attempts TO service_role;

DROP TRIGGER IF EXISTS auth_login_attempts_updated_at ON public.auth_login_attempts;
CREATE TRIGGER auth_login_attempts_updated_at
  BEFORE UPDATE ON public.auth_login_attempts
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- 3. Perbarui katalog admin_list_student_accounts (tampilkan login_nim & status password awal)
DROP FUNCTION IF EXISTS public.admin_list_student_accounts();

CREATE FUNCTION public.admin_list_student_accounts()
RETURNS TABLE (
  user_id uuid,
  login_nim text,
  is_active boolean,
  initial_password_change_recommended boolean,
  password_changed_at timestamptz,
  linked_at timestamptz,
  respondent_id uuid,
  full_name text,
  nim text,
  class_type text,
  cohort_year integer,
  study_program_name text,
  concentration_name text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat melihat daftar akun mahasiswa.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    sa.user_id,
    sa.login_nim,
    sa.is_active,
    sa.initial_password_change_recommended,
    sa.password_changed_at,
    sa.linked_at,
    sa.respondent_id,
    r.full_name,
    r.nim,
    r.class_type::text,
    r.cohort_year,
    coalesce(sp.name, '-') AS study_program_name,
    coalesce(c.name, '-') AS concentration_name
  FROM public.student_accounts sa
  JOIN public.respondents r ON r.id = sa.respondent_id
  LEFT JOIN public.study_programs sp ON sp.id = r.study_program_id
  LEFT JOIN public.concentrations c ON c.id = r.concentration_id
  ORDER BY sa.linked_at DESC, r.full_name ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_student_accounts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_student_accounts() TO authenticated, service_role;
