-- ============================================================================
-- Migration 0008: Advisor Admin-Only Verification (No Email Activation Required)
-- ============================================================================
-- Tujuan:
--   1. Menghilangkan kewajiban verifikasi email / kode aktivasi saat
--      pendaftaran Dosen PA sehingga verifikasi dilakukan langsung oleh Admin.
--   2. Memperbarui is_approved_advisor(), admin_approve_advisor(), dan
--      admin_set_advisor_status() agar tidak lagi menolak akun PA dengan
--      email_confirmed_at NULL.
--   3. Mengonfirmasi email_confirmed_at pada akun Dosen PA yang sudah sempat
--      terdaftar sebelumnya agar tetap bisa masuk dan diverifikasi Admin.
-- Objek Database yang Terdampak:
--   - FUNCTION public.is_approved_advisor()
--   - FUNCTION public.admin_approve_advisor(uuid)
--   - FUNCTION public.admin_set_advisor_status(uuid, text, text)
--   - UPDATE one-time auth.users untuk baris yang sudah ada di public.advisors
-- Ketergantungan:
--   - Migration 0001 s.d. 0007 sudah diterapkan.
-- Dampak Terhadap Data Lama:
--   - ZERO DATA LOSS. Hanya melengkapi email_confirmed_at untuk akun PA
--     yang sudah terdaftar agar tidak terblokir saat login.
-- ============================================================================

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
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'advisor'::public.user_role
      AND a.approval_status = 'APPROVED'::public.advisor_approval_status
  );
$$;

CREATE OR REPLACE FUNCTION public.admin_approve_advisor(
  p_advisor_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_advisor public.advisors%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat menyetujui PA.' USING ERRCODE = '42501';
  END IF;

  SELECT a.*
  INTO v_advisor
  FROM public.advisors a
  JOIN public.profiles p ON p.id = a.user_id
  WHERE a.user_id = p_advisor_user_id
    AND p.role = 'advisor'::public.user_role
  FOR UPDATE OF a;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Akun Dosen PA tidak ditemukan.' USING ERRCODE = 'P0002';
  END IF;

  IF v_advisor.approval_status NOT IN (
    'PENDING'::public.advisor_approval_status,
    'REJECTED'::public.advisor_approval_status
  ) THEN
    RAISE EXCEPTION 'Hanya pengajuan PA berstatus PENDING atau REJECTED yang dapat disetujui.' USING ERRCODE = '22023';
  END IF;

  UPDATE auth.users
  SET email_confirmed_at = coalesce(email_confirmed_at, now())
  WHERE id = p_advisor_user_id
    AND email_confirmed_at IS NULL;

  UPDATE public.advisors
  SET
    approval_status = 'APPROVED'::public.advisor_approval_status,
    rejection_reason = NULL,
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    approved_at = coalesce(approved_at, now()),
    suspended_at = NULL
  WHERE user_id = p_advisor_user_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_advisor_status(
  p_advisor_user_id uuid,
  p_status text,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_norm_status text := upper(trim(coalesce(p_status, '')));
  v_target_status public.advisor_approval_status;
  v_clean_reason text := nullif(trim(coalesce(p_reason, '')), '');
  v_advisor public.advisors%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat mengubah status PA.' USING ERRCODE = '42501';
  END IF;

  IF v_norm_status NOT IN ('PENDING', 'APPROVED', 'REJECTED', 'SUSPENDED') THEN
    RAISE EXCEPTION 'Status PA tidak valid.' USING ERRCODE = '22023';
  END IF;

  v_target_status := v_norm_status::public.advisor_approval_status;

  IF v_target_status = 'REJECTED'::public.advisor_approval_status
     AND length(coalesce(v_clean_reason, '')) < 3 THEN
    RAISE EXCEPTION 'Alasan penolakan wajib diisi minimal 3 karakter.' USING ERRCODE = '22023';
  END IF;

  SELECT a.*
  INTO v_advisor
  FROM public.advisors a
  JOIN public.profiles p ON p.id = a.user_id
  WHERE a.user_id = p_advisor_user_id
    AND p.role = 'advisor'::public.user_role
  FOR UPDATE OF a;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Akun Dosen PA tidak ditemukan.' USING ERRCODE = 'P0002';
  END IF;

  IF v_target_status = 'APPROVED'::public.advisor_approval_status THEN
    UPDATE auth.users
    SET email_confirmed_at = coalesce(email_confirmed_at, now())
    WHERE id = p_advisor_user_id
      AND email_confirmed_at IS NULL;
  END IF;

  UPDATE public.advisors
  SET
    approval_status = v_target_status,
    rejection_reason = CASE
      WHEN v_target_status IN ('REJECTED'::public.advisor_approval_status, 'SUSPENDED'::public.advisor_approval_status)
        THEN coalesce(v_clean_reason, rejection_reason)
      ELSE NULL
    END,
    reviewed_by = v_admin_id,
    reviewed_at = now(),
    approved_at = CASE
      WHEN v_target_status = 'APPROVED'::public.advisor_approval_status THEN coalesce(approved_at, now())
      ELSE approved_at
    END,
    suspended_at = CASE
      WHEN v_target_status = 'SUSPENDED'::public.advisor_approval_status THEN now()
      WHEN v_target_status = 'APPROVED'::public.advisor_approval_status THEN NULL
      ELSE suspended_at
    END
  WHERE user_id = p_advisor_user_id;
END;
$$;

-- Konfirmasi akun PA yang mungkin sudah sempat mendaftar via signUp() lama
UPDATE auth.users u
SET email_confirmed_at = coalesce(u.email_confirmed_at, now())
FROM public.advisors a
WHERE a.user_id = u.id
  AND u.email_confirmed_at IS NULL;
