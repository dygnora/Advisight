-- ============================================================================
-- Migration 0003: Auth Triggers, Role Guard Functions, and RLS Helpers
-- ============================================================================
-- Tujuan:
--   1. Menghentikan default role 'interviewer' pada public.profiles & handle_new_user().
--   2. Memperbarui handle_new_user() agar registrasi publik selalu menghasilkan
--      role 'advisor' + baris advisors berstatus 'PENDING', mengabaikan metadata
--      'role' dari client, dan hanya mengizinkan role 'student'/'admin' lewat
--      app_metadata yang ditulis service_role / Admin API.
--   3. Menambahkan guard_profile_updates() & trigger integritas role tabel
--      advisors serta student_accounts agar non-Admin tidak bisa mutasi role/id.
--   4. Membuat helper SECURITY DEFINER terstandar (is_admin, is_approved_advisor,
--      is_linked_active_student, can_access_respondent) dengan SET search_path = ''
--      serta memperketat is_staff() agar hanya mengizinkan role 'admin'.
--   5. Mengamankan search_path pada set_updated_at() (Advisor 0011).
-- Objek Database yang Terdampak:
--   - ALTER TABLE public.profiles (DEFAULT role)
--   - FUNCTION public.set_updated_at()
--   - FUNCTION public.is_admin(), public.is_approved_advisor(),
--              public.is_linked_active_student(), public.can_access_respondent(uuid),
--              public.is_staff()
--   - FUNCTION & TRIGGER public.handle_new_user()
--   - FUNCTION & TRIGGER public.guard_profile_updates()
--   - FUNCTION & TRIGGER public.enforce_advisor_profile_role()
--   - FUNCTION & TRIGGER public.enforce_student_account_profile_role()
-- Ketergantungan:
--   - Migration 0001 dan 0002 sudah di-commit ('advisor' & 'student' tersedia).
-- Dampak Terhadap Data Lama:
--   - 5 akun Admin eksisting tetap utuh sebagai 'admin' dengan profil existing.
--   - Peringatan prasyarat eksekusi: pastikan 0 akun aktif di AkademikQ yang
--     masih memakai role 'interviewer' sebelum memperketat is_staff(). (Hasil
--     audit produksi menunjukkan 0 baris 'interviewer' & 5 baris 'admin').
-- Risiko:
--   - Jika masih ada akun 'interviewer' di lingkungan uji lain, akun tersebut
--     akan tertolak (fail-closed) sampai dimigrasikan secara eksplisit oleh Admin.
-- Cara Memverifikasi Hasil:
--   - SignUp user baru via client metadata role='admin' -> profil tetap 'advisor'
--     dan advisors.approval_status = 'PENDING'.
--   - UPDATE public.profiles SET role = 'admin' sebagai PA/Student -> error 42501.
--   - Cek public.is_admin(), public.is_approved_advisor(), can_access_respondent().
-- Catatan Rollback Non-Destruktif:
--   - Kembalikan definisi handle_new_user() dan is_staff() dari snapshot baseline
--     serta DROP TRIGGER sementara jika perlu, tanpa menghapus data profiles/advisors.
-- ============================================================================

-- 1. Hentikan default 'interviewer' pada skema tabel profiles
ALTER TABLE public.profiles
  ALTER COLUMN role SET DEFAULT 'advisor'::public.user_role;

-- 2. Amankan mutable search_path pada trigger helper timestamp eksisting
ALTER FUNCTION public.set_updated_at() SET search_path = '';

-- 3. Helper otorisasi inti (SECURITY DEFINER, search_path = '')
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'admin'::public.user_role
  );
$$;

CREATE OR REPLACE FUNCTION public.is_approved_advisor()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN public.advisors a ON a.user_id = p.id
    JOIN auth.users u ON u.id = p.id
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'advisor'::public.user_role
      AND a.approval_status = 'APPROVED'::public.advisor_approval_status
      AND u.email_confirmed_at IS NOT NULL
  );
$$;

CREATE OR REPLACE FUNCTION public.is_linked_active_student()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN public.student_accounts sa ON sa.user_id = p.id
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'student'::public.user_role
      AND sa.is_active = true
  );
$$;

CREATE OR REPLACE FUNCTION public.can_access_respondent(p_respondent_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p_respondent_id IS NOT NULL
    AND (
      public.is_admin()
      OR (
        public.is_approved_advisor()
        AND EXISTS (
          SELECT 1
          FROM public.advisor_student_assignments asa
          WHERE asa.advisor_id = (SELECT auth.uid())
            AND asa.respondent_id = p_respondent_id
            AND asa.is_active = true
        )
      )
      OR (
        public.is_linked_active_student()
        AND EXISTS (
          SELECT 1
          FROM public.student_accounts sa
          WHERE sa.user_id = (SELECT auth.uid())
            AND sa.respondent_id = p_respondent_id
            AND sa.is_active = true
        )
      )
    );
$$;

-- Pertahankan nama fungsi is_staff() untuk kompatibilitas dependensi, namun
-- perketat definisinya agar tidak lagi meloloskan role legacy 'interviewer'.
CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT public.is_admin();
$$;

-- 4. Trigger auth.users -> profiles (+ advisors untuk registrasi publik PA)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_provisioned_role text := lower(trim(coalesce(new.raw_app_meta_data ->> 'provisioned_role', '')));
  v_full_name text;
  v_identity_note text;
BEGIN
  v_full_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
    'Pengguna Advisight'
  );
  v_identity_note := nullif(trim(coalesce(new.raw_user_meta_data ->> 'identity_note', '')), '');

  -- Hanya raw_app_meta_data (yang hanya bisa ditulis service_role/Auth Admin API)
  -- yang dipercaya untuk role 'student' atau 'admin'.
  IF v_provisioned_role = 'student' THEN
    INSERT INTO public.profiles (id, full_name, role)
    VALUES (new.id, v_full_name, 'student'::public.user_role);
    RETURN new;
  ELSIF v_provisioned_role = 'admin' THEN
    INSERT INTO public.profiles (id, full_name, role)
    VALUES (new.id, v_full_name, 'admin'::public.user_role);
    RETURN new;
  END IF;

  -- Registrasi mandiri publik selalu dibuat sebagai Dosen PA PENDING
  -- dan mengabaikan field raw_user_meta_data ->> 'role'.
  INSERT INTO public.profiles (id, full_name, role)
  VALUES (new.id, v_full_name, 'advisor'::public.user_role);

  INSERT INTO public.advisors (user_id, approval_status, identity_note)
  VALUES (new.id, 'PENDING'::public.advisor_approval_status, v_identity_note);

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 5. Cegah mutasi id atau role oleh pengguna non-Admin pada public.profiles
--    PENTING: Wajib SECURITY INVOKER agar current_user mencerminkan role eksekutor
--    aktual ('authenticated', 'anon', 'service_role', 'postgres'), bukan owner 'postgres'.
CREATE OR REPLACE FUNCTION public.guard_profile_updates()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
  v_is_privileged_session boolean := (
    current_user IN ('postgres', 'supabase_admin', 'supabase_auth_admin', 'service_role')
    OR coalesce(current_setting('role', true), '') = 'service_role'
  );
BEGIN
  IF v_is_privileged_session THEN
    RETURN new;
  END IF;

  IF new.id IS DISTINCT FROM old.id THEN
    RAISE EXCEPTION 'Profile ID cannot be modified.' USING ERRCODE = '42501';
  END IF;

  IF new.role IS DISTINCT FROM old.role THEN
    IF NOT public.is_admin() THEN
      RAISE EXCEPTION 'Only administrators can modify user roles.' USING ERRCODE = '42501';
    END IF;
  END IF;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS guard_profile_updates_trigger ON public.profiles;
CREATE TRIGGER guard_profile_updates_trigger
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_profile_updates();

-- 6. Integritas role antar-tabel (advisors <-> role 'advisor', student_accounts <-> role 'student')
CREATE OR REPLACE FUNCTION public.enforce_advisor_profile_role()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_role public.user_role;
BEGIN
  SELECT p.role INTO v_role
  FROM public.profiles p
  WHERE p.id = new.user_id;

  IF v_role IS DISTINCT FROM 'advisor'::public.user_role THEN
    RAISE EXCEPTION 'Target user profile must have role advisor.' USING ERRCODE = '23514';
  END IF;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS enforce_advisor_profile_role_trigger ON public.advisors;
CREATE TRIGGER enforce_advisor_profile_role_trigger
  BEFORE INSERT OR UPDATE OF user_id ON public.advisors
  FOR EACH ROW EXECUTE FUNCTION public.enforce_advisor_profile_role();

CREATE OR REPLACE FUNCTION public.enforce_student_account_profile_role()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_role public.user_role;
BEGIN
  SELECT p.role INTO v_role
  FROM public.profiles p
  WHERE p.id = new.user_id;

  IF v_role IS DISTINCT FROM 'student'::public.user_role THEN
    RAISE EXCEPTION 'Target user profile must have role student.' USING ERRCODE = '23514';
  END IF;

  RETURN new;
END;
$$;

DROP TRIGGER IF EXISTS enforce_student_account_profile_role_trigger ON public.student_accounts;
CREATE TRIGGER enforce_student_account_profile_role_trigger
  BEFORE INSERT OR UPDATE OF user_id ON public.student_accounts
  FOR EACH ROW EXECUTE FUNCTION public.enforce_student_account_profile_role();
