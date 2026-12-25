-- ============================================================================
-- Migration 0005: Multi-Role Administration and Advisor RPCs
-- ============================================================================
-- Tujuan:
--   Menyediakan 12 RPC transaksi aman sesuai kontrak FASE 3 Flutter Advisight:
--   - PA Resubmit: advisor_resubmit_registration(p_full_name, p_identity_note)
--   - Manajemen PA Admin: admin_list_advisors, admin_approve_advisor,
--     admin_reject_advisor, admin_set_advisor_status
--   - Manajemen Akun Mahasiswa Admin: admin_list_unlinked_respondents,
--     admin_list_student_accounts
--   - Penugasan PA Fleksibel Admin: admin_list_assignment_candidates,
--     admin_list_assignment_history, admin_assign_students_to_advisor,
--     admin_transfer_student_advisor, admin_unassign_student_advisor
-- Objek Database yang Terdampak:
--   - 12 FUNCTION SECURITY DEFINER pada schema public (SET search_path = '')
--   - TIDAK menyentuh 2 RPC legacy: lookup_student_tsukamoto_by_nim dan
--     lookup_student_fc_by_nim.
-- Ketergantungan:
--   - Migration 0001, 0002, 0003, dan 0004.
-- Dampak Terhadap Data Lama:
--   - ZERO DATA LOSS. Tidak mengubah data responden maupun 5 akun Admin.
--   - Seluruh pengakhiran / pemindahan PA menyimpan histori penugasan.
-- Risiko:
--   - Karena memakai SECURITY DEFINER, ACL eksekusi WAJIB dikunci ketat pada
--     Migration 0006 + pemeriksaan public.is_admin() di dalam setiap RPC admin_*.
-- Cara Memverifikasi Hasil:
--   - Panggil RPC admin_* menggunakan JWT PA / Mahasiswa -> harus gagal 42501.
--   - Uji batch assign bersamaan terhadap respondent_id sama -> bebas race
--     condition karena row lock deterministik (ORDER BY id FOR UPDATE).
-- Catatan Rollback Non-Destruktif:
--   - REVOKE EXECUTE pada RPC baru atau DROP FUNCTION RPC baru tanpa
--     menghapus data advisors / student_accounts / advisor_student_assignments.
-- ============================================================================

-- 1. Dosen PA mengajukan ulang pendaftaran setelah ditolak (REJECTED -> PENDING)
CREATE OR REPLACE FUNCTION public.advisor_resubmit_registration(
  p_full_name text,
  p_identity_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := (SELECT auth.uid());
  v_clean_name text := trim(coalesce(p_full_name, ''));
  v_clean_note text := nullif(trim(coalesce(p_identity_note, '')), '');
  v_role public.user_role;
  v_advisor public.advisors%ROWTYPE;
  v_history_entry jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.' USING ERRCODE = '42501';
  END IF;

  IF length(v_clean_name) < 3 THEN
    RAISE EXCEPTION 'Nama lengkap minimal 3 karakter.' USING ERRCODE = '22023';
  END IF;

  SELECT p.role INTO v_role
  FROM public.profiles p
  WHERE p.id = v_uid;

  IF v_role IS DISTINCT FROM 'advisor'::public.user_role THEN
    RAISE EXCEPTION 'Hanya akun Dosen PA yang dapat mengajukan ulang registrasi.' USING ERRCODE = '42501';
  END IF;

  SELECT *
  INTO v_advisor
  FROM public.advisors a
  WHERE a.user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Data registrasi Dosen PA tidak ditemukan.' USING ERRCODE = 'P0002';
  END IF;

  IF v_advisor.approval_status <> 'REJECTED'::public.advisor_approval_status THEN
    RAISE EXCEPTION 'Pengajuan ulang hanya diizinkan untuk akun berstatus REJECTED.' USING ERRCODE = '42501';
  END IF;

  v_history_entry := jsonb_build_object(
    'rejected_at', v_advisor.reviewed_at,
    'reviewed_by', v_advisor.reviewed_by,
    'reason', v_advisor.rejection_reason,
    'resubmitted_at', now()
  );

  UPDATE public.profiles
  SET full_name = v_clean_name
  WHERE id = v_uid;

  UPDATE public.advisors
  SET
    approval_status = 'PENDING'::public.advisor_approval_status,
    identity_note = coalesce(v_clean_note, identity_note),
    rejection_reason = NULL,
    rejection_history = coalesce(rejection_history, '[]'::jsonb) || jsonb_build_array(v_history_entry),
    resubmitted_at = now(),
    reviewed_by = NULL,
    reviewed_at = NULL
  WHERE user_id = v_uid;

  RETURN jsonb_build_object(
    'user_id', v_uid,
    'approval_status', 'PENDING',
    'resubmitted_at', now()
  );
END;
$$;

-- 2. Admin daftar seluruh akun Dosen PA
CREATE OR REPLACE FUNCTION public.admin_list_advisors()
RETURNS TABLE (
  user_id uuid,
  full_name text,
  email text,
  is_email_verified boolean,
  approval_status text,
  created_at timestamptz,
  identity_note text,
  rejection_reason text,
  reviewed_at timestamptz,
  approved_at timestamptz,
  active_student_count bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang diizinkan.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    a.user_id,
    p.full_name,
    u.email::text,
    (u.email_confirmed_at IS NOT NULL) AS is_email_verified,
    a.approval_status::text,
    a.created_at,
    a.identity_note,
    a.rejection_reason,
    a.reviewed_at,
    a.approved_at,
    coalesce(cnt.active_cnt, 0)::bigint AS active_student_count
  FROM public.advisors a
  JOIN public.profiles p ON p.id = a.user_id
  JOIN auth.users u ON u.id = a.user_id
  LEFT JOIN (
    SELECT asa.advisor_id, count(*)::bigint AS active_cnt
    FROM public.advisor_student_assignments asa
    WHERE asa.is_active = true
    GROUP BY asa.advisor_id
  ) cnt ON cnt.advisor_id = a.user_id
  WHERE p.role = 'advisor'::public.user_role
  ORDER BY
    CASE a.approval_status
      WHEN 'PENDING'::public.advisor_approval_status THEN 1
      WHEN 'REJECTED'::public.advisor_approval_status THEN 2
      WHEN 'APPROVED'::public.advisor_approval_status THEN 3
      ELSE 4
    END,
    a.created_at DESC;
END;
$$;

-- 3. Admin menyetujui registrasi PA (PENDING -> APPROVED)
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
  v_email_confirmed boolean;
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

  IF v_advisor.approval_status <> 'PENDING'::public.advisor_approval_status THEN
    RAISE EXCEPTION 'Hanya pengajuan PA berstatus PENDING yang dapat disetujui langsung.' USING ERRCODE = '22023';
  END IF;

  SELECT (u.email_confirmed_at IS NOT NULL)
  INTO v_email_confirmed
  FROM auth.users u
  WHERE u.id = p_advisor_user_id;

  IF coalesce(v_email_confirmed, false) = false THEN
    RAISE EXCEPTION 'Email Dosen PA belum terverifikasi. Pastikan PA memverifikasi email terlebih dahulu.' USING ERRCODE = '22023';
  END IF;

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

-- 4. Admin menolak registrasi PA (PENDING -> REJECTED)
CREATE OR REPLACE FUNCTION public.admin_reject_advisor(
  p_advisor_user_id uuid,
  p_reason text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_clean_reason text := trim(coalesce(p_reason, ''));
  v_advisor public.advisors%ROWTYPE;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat menolak registrasi PA.' USING ERRCODE = '42501';
  END IF;

  IF length(v_clean_reason) < 3 THEN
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

  IF v_advisor.approval_status <> 'PENDING'::public.advisor_approval_status THEN
    RAISE EXCEPTION 'Penolakan langsung hanya berlaku untuk pengajuan berstatus PENDING.' USING ERRCODE = '22023';
  END IF;

  UPDATE public.advisors
  SET
    approval_status = 'REJECTED'::public.advisor_approval_status,
    rejection_reason = v_clean_reason,
    reviewed_by = v_admin_id,
    reviewed_at = now()
  WHERE user_id = p_advisor_user_id;
END;
$$;

-- 5. Admin mengubah status PA (SUSPENDED / aktifkan kembali ke APPROVED)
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
    IF NOT EXISTS (
      SELECT 1 FROM auth.users u
      WHERE u.id = p_advisor_user_id AND u.email_confirmed_at IS NOT NULL
    ) THEN
      RAISE EXCEPTION 'Email Dosen PA belum terverifikasi.' USING ERRCODE = '22023';
    END IF;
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

-- 6. Admin daftar responden AkademikQ yang belum memiliki akun Mahasiswa (1:1)
CREATE OR REPLACE FUNCTION public.admin_list_unlinked_respondents()
RETURNS TABLE (
  respondent_id uuid,
  respondent_code text,
  full_name text,
  nim text,
  class_type text,
  cohort_year integer,
  study_program_id uuid,
  study_program_name text,
  concentration_id uuid,
  concentration_name text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat melihat kandidat responden.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    r.id AS respondent_id,
    r.respondent_code,
    r.full_name,
    r.nim,
    r.class_type::text,
    r.cohort_year,
    r.study_program_id,
    coalesce(sp.name, '-') AS study_program_name,
    r.concentration_id,
    coalesce(c.name, '-') AS concentration_name
  FROM public.respondents r
  LEFT JOIN public.study_programs sp ON sp.id = r.study_program_id
  LEFT JOIN public.concentrations c ON c.id = r.concentration_id
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.student_accounts sa
    WHERE sa.respondent_id = r.id
  )
  ORDER BY r.cohort_year DESC, r.full_name ASC;
END;
$$;

-- 7. Admin daftar akun Mahasiswa yang sudah terhubung 1:1
CREATE OR REPLACE FUNCTION public.admin_list_student_accounts()
RETURNS TABLE (
  user_id uuid,
  email text,
  is_active boolean,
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
    u.email::text,
    sa.is_active,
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
  JOIN auth.users u ON u.id = sa.user_id
  LEFT JOIN public.study_programs sp ON sp.id = r.study_program_id
  LEFT JOIN public.concentrations c ON c.id = r.concentration_id
  ORDER BY sa.linked_at DESC, r.full_name ASC;
END;
$$;

-- 8. Admin daftar kandidat mahasiswa untuk penugasan PA fleksibel
CREATE OR REPLACE FUNCTION public.admin_list_assignment_candidates()
RETURNS TABLE (
  respondent_id uuid,
  respondent_code text,
  full_name text,
  nim text,
  class_type text,
  cohort_year integer,
  study_program_id uuid,
  study_program_name text,
  concentration_id uuid,
  concentration_name text,
  active_advisor_id uuid,
  active_advisor_name text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat melihat daftar kandidat penugasan.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    r.id AS respondent_id,
    r.respondent_code,
    r.full_name,
    r.nim,
    r.class_type::text,
    r.cohort_year,
    r.study_program_id,
    coalesce(sp.name, '-') AS study_program_name,
    r.concentration_id,
    coalesce(c.name, '-') AS concentration_name,
    asa.advisor_id AS active_advisor_id,
    ap.full_name AS active_advisor_name
  FROM public.respondents r
  LEFT JOIN public.study_programs sp ON sp.id = r.study_program_id
  LEFT JOIN public.concentrations c ON c.id = r.concentration_id
  LEFT JOIN public.advisor_student_assignments asa
    ON asa.respondent_id = r.id
   AND asa.is_active = true
  LEFT JOIN public.profiles ap ON ap.id = asa.advisor_id
  ORDER BY r.cohort_year DESC, r.full_name ASC;
END;
$$;

-- 9. Admin daftar riwayat penugasan & perpindahan PA
CREATE OR REPLACE FUNCTION public.admin_list_assignment_history(
  p_advisor_id uuid DEFAULT NULL,
  p_respondent_id uuid DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  advisor_id uuid,
  advisor_name text,
  respondent_id uuid,
  student_name text,
  student_nim text,
  class_type text,
  concentration_name text,
  is_active boolean,
  assigned_at timestamptz,
  ended_at timestamptz,
  assigned_by_name text,
  assignment_note text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat melihat riwayat penugasan.' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    asa.id,
    asa.advisor_id,
    coalesce(pa.full_name, '-') AS advisor_name,
    asa.respondent_id,
    r.full_name AS student_name,
    r.nim AS student_nim,
    r.class_type::text,
    coalesce(c.name, '-') AS concentration_name,
    asa.is_active,
    asa.assigned_at,
    asa.ended_at,
    adm.full_name AS assigned_by_name,
    asa.assignment_note
  FROM public.advisor_student_assignments asa
  JOIN public.respondents r ON r.id = asa.respondent_id
  LEFT JOIN public.concentrations c ON c.id = r.concentration_id
  LEFT JOIN public.profiles pa ON pa.id = asa.advisor_id
  LEFT JOIN public.profiles adm ON adm.id = asa.assigned_by
  WHERE (p_advisor_id IS NULL OR asa.advisor_id = p_advisor_id)
    AND (p_respondent_id IS NULL OR asa.respondent_id = p_respondent_id)
  ORDER BY asa.is_active DESC, asa.assigned_at DESC;
END;
$$;

-- 10. Admin menugaskan sekelompok mahasiswa ke satu PA (dengan lock anti-race condition)
CREATE OR REPLACE FUNCTION public.admin_assign_students_to_advisor(
  p_advisor_id uuid,
  p_respondent_ids uuid[],
  p_transfer_existing boolean DEFAULT false,
  p_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_clean_note text := nullif(trim(coalesce(p_note, '')), '');
  v_target_ids uuid[];
  v_existing_count integer;
  v_conflict_count integer;
  v_rid uuid;
  v_current_advisor uuid;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat mengatur penugasan PA.' USING ERRCODE = '42501';
  END IF;

  IF p_advisor_id IS NULL THEN
    RAISE EXCEPTION 'Dosen PA tujuan wajib dipilih.' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.advisors a
    JOIN public.profiles p ON p.id = a.user_id
    WHERE a.user_id = p_advisor_id
      AND p.role = 'advisor'::public.user_role
      AND a.approval_status = 'APPROVED'::public.advisor_approval_status
  ) THEN
    RAISE EXCEPTION 'Dosen PA tujuan tidak ditemukan atau belum berstatus APPROVED.' USING ERRCODE = '22023';
  END IF;

  SELECT coalesce(array_agg(DISTINCT x ORDER BY x), ARRAY[]::uuid[])
  INTO v_target_ids
  FROM unnest(coalesce(p_respondent_ids, ARRAY[]::uuid[])) AS t(x)
  WHERE x IS NOT NULL;

  IF coalesce(array_length(v_target_ids, 1), 0) = 0 THEN
    RAISE EXCEPTION 'Pilih minimal satu mahasiswa untuk ditugaskan.' USING ERRCODE = '22023';
  END IF;

  -- Lock baris respondents secara terurut untuk mencegah deadlock & race condition
  SELECT count(*)
  INTO v_existing_count
  FROM (
    SELECT r.id
    FROM public.respondents r
    WHERE r.id = ANY(v_target_ids)
    ORDER BY r.id
    FOR UPDATE
  ) locked_respondents;

  IF v_existing_count <> array_length(v_target_ids, 1) THEN
    RAISE EXCEPTION 'Sebagian mahasiswa tidak ditemukan pada data responden AkademikQ.' USING ERRCODE = 'P0002';
  END IF;

  IF NOT p_transfer_existing THEN
    SELECT count(*)
    INTO v_conflict_count
    FROM public.advisor_student_assignments asa
    WHERE asa.respondent_id = ANY(v_target_ids)
      AND asa.is_active = true
      AND asa.advisor_id <> p_advisor_id;

    IF v_conflict_count > 0 THEN
      RAISE EXCEPTION 'Sebagian mahasiswa sudah memiliki PA aktif. Aktifkan opsi pemindahan PA untuk melanjutkan.' USING ERRCODE = '23505';
    END IF;
  END IF;

  FOREACH v_rid IN ARRAY v_target_ids LOOP
    SELECT asa.advisor_id
    INTO v_current_advisor
    FROM public.advisor_student_assignments asa
    WHERE asa.respondent_id = v_rid
      AND asa.is_active = true
    FOR UPDATE;

    IF FOUND THEN
      IF v_current_advisor = p_advisor_id THEN
        CONTINUE;
      END IF;

      UPDATE public.advisor_student_assignments
      SET
        is_active = false,
        ended_at = now(),
        ended_by = v_admin_id
      WHERE respondent_id = v_rid
        AND is_active = true;
    END IF;

    INSERT INTO public.advisor_student_assignments (
      advisor_id,
      respondent_id,
      is_active,
      assigned_by,
      assigned_at,
      assignment_note
    ) VALUES (
      p_advisor_id,
      v_rid,
      true,
      v_admin_id,
      now(),
      v_clean_note
    );
  END LOOP;
END;
$$;

-- 11. Admin memindahkan satu mahasiswa ke PA baru (dengan histori dipertahankan)
CREATE OR REPLACE FUNCTION public.admin_transfer_student_advisor(
  p_respondent_id uuid,
  p_new_advisor_id uuid,
  p_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat memindahkan PA mahasiswa.' USING ERRCODE = '42501';
  END IF;

  PERFORM public.admin_assign_students_to_advisor(
    p_advisor_id => p_new_advisor_id,
    p_respondent_ids => ARRAY[p_respondent_id],
    p_transfer_existing => true,
    p_note => p_note
  );
END;
$$;

-- 12. Admin mengakhiri penugasan aktif mahasiswa (menjaga riwayat tetap utuh)
CREATE OR REPLACE FUNCTION public.admin_unassign_student_advisor(
  p_respondent_id uuid,
  p_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_admin_id uuid := (SELECT auth.uid());
  v_clean_note text := nullif(trim(coalesce(p_note, '')), '');
  v_active_id uuid;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Akses ditolak. Hanya Admin yang dapat mengakhiri penugasan PA.' USING ERRCODE = '42501';
  END IF;

  IF p_respondent_id IS NULL THEN
    RAISE EXCEPTION 'ID mahasiswa tidak valid.' USING ERRCODE = '22023';
  END IF;

  SELECT asa.id
  INTO v_active_id
  FROM public.advisor_student_assignments asa
  WHERE asa.respondent_id = p_respondent_id
    AND asa.is_active = true
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mahasiswa tidak memiliki penugasan PA aktif.' USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.advisor_student_assignments
  SET
    is_active = false,
    ended_at = now(),
    ended_by = v_admin_id,
    assignment_note = coalesce(v_clean_note, assignment_note)
  WHERE id = v_active_id;
END;
$$;
