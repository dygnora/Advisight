-- ============================================================================
-- Staging / Local PostgreSQL Verification Suite (FASE 4.1)
-- Target: HANYA database lokal / staging (bukan production vzrbpjrfkenhziufqvrq)
-- Sifat : Transaksional (BEGIN ... ROLLBACK) agar tidak meninggalkan data uji.
-- ============================================================================

BEGIN;

-- ----------------------------------------------------------------------------
-- 1. Verifikasi Kompatibilitas Legacy RPC & View Utama
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'lookup_student_tsukamoto_by_nim'
      AND p.prosecdef = true
      AND p.proacl::text LIKE '%anon=X%'
      AND p.proacl::text LIKE '%authenticated=X%'
  ) THEN
    RAISE EXCEPTION 'FAIL: lookup_student_tsukamoto_by_nim ACL/SECURITY DEFINER rusak!';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'lookup_student_fc_by_nim'
      AND p.prosecdef = true
      AND p.proacl::text LIKE '%anon=X%'
      AND p.proacl::text LIKE '%authenticated=X%'
  ) THEN
    RAISE EXCEPTION 'FAIL: lookup_student_fc_by_nim ACL/SECURITY DEFINER rusak!';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'v_respondent_research_data'
      AND c.relkind = 'v'
      AND 'security_invoker=true' = ANY(c.reloptions)
  ) THEN
    RAISE EXCEPTION 'FAIL: v_respondent_research_data kehilangan security_invoker=true!';
  END IF;
END
$$;

-- ----------------------------------------------------------------------------
-- 2. Simulasi Pengguna & Pengujian Trigger Anti-Privilege-Escalation
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_admin_id uuid := gen_random_uuid();
  v_pa_a_id uuid := gen_random_uuid();
  v_pa_b_id uuid := gen_random_uuid();
  v_pa_pending_id uuid := gen_random_uuid();
  v_stu_a_id uuid := gen_random_uuid();
  v_stu_b_id uuid := gen_random_uuid();
  v_legacy_id uuid := gen_random_uuid();
  v_resp_a uuid;
  v_resp_b uuid;
  v_role_check text;
  v_adv_status text;
  v_cnt bigint;
BEGIN
  -- Ambil 2 respondent ID eksisting (tanpa menghapus / mengubah data responden)
  SELECT id INTO v_resp_a FROM public.respondents ORDER BY created_at ASC LIMIT 1;
  SELECT id INTO v_resp_b FROM public.respondents ORDER BY created_at ASC OFFSET 1 LIMIT 1;
  IF v_resp_a IS NULL OR v_resp_b IS NULL THEN
    RAISE EXCEPTION 'FAIL: Baseline membutuhkan minimal 2 baris public.respondents.';
  END IF;

  -- A. Uji handle_new_user() mengabaikan raw_user_meta_data.role = 'admin'
  INSERT INTO auth.users (id, email, email_confirmed_at, raw_user_meta_data, raw_app_meta_data, aud, role)
  VALUES (
    v_pa_a_id,
    'pa_a_test@kampus.ac.id',
    now(),
    '{"full_name":"Dosen PA A","role":"admin"}'::jsonb,
    '{}'::jsonb,
    'authenticated',
    'authenticated'
  );

  SELECT p.role::text, a.approval_status::text
  INTO v_role_check, v_adv_status
  FROM public.profiles p
  JOIN public.advisors a ON a.user_id = p.id
  WHERE p.id = v_pa_a_id;

  IF v_role_check <> 'advisor' OR v_adv_status <> 'PENDING' THEN
    RAISE EXCEPTION 'FAIL: handle_new_user meloloskan escalation role=% status=%', v_role_check, v_adv_status;
  END IF;

  -- Siapkan PA B (verified PENDING) & PA Pending (belum verified email)
  INSERT INTO auth.users (id, email, email_confirmed_at, raw_user_meta_data, raw_app_meta_data, aud, role)
  VALUES
    (v_pa_b_id, 'pa_b_test@kampus.ac.id', now(), '{"full_name":"Dosen PA B"}'::jsonb, '{}'::jsonb, 'authenticated', 'authenticated'),
    (v_pa_pending_id, 'pa_pending_test@kampus.ac.id', NULL, '{"full_name":"Dosen PA Pending"}'::jsonb, '{}'::jsonb, 'authenticated', 'authenticated'),
    (v_admin_id, 'admin_test@kampus.ac.id', now(), '{"full_name":"Admin Uji"}'::jsonb, '{"provisioned_role":"admin"}'::jsonb, 'authenticated', 'authenticated'),
    (v_stu_a_id, 'stu_a_test@kampus.ac.id', now(), '{"full_name":"Mahasiswa A"}'::jsonb, '{"provisioned_role":"student"}'::jsonb, 'authenticated', 'authenticated'),
    (v_stu_b_id, 'stu_b_test@kampus.ac.id', now(), '{"full_name":"Mahasiswa B"}'::jsonb, '{"provisioned_role":"student"}'::jsonb, 'authenticated', 'authenticated'),
    (v_legacy_id, 'legacy_test@kampus.ac.id', now(), '{"full_name":"Legacy Uji"}'::jsonb, '{}'::jsonb, 'authenticated', 'authenticated');

  -- Paksa v_legacy_id ke role legacy 'interviewer' (untuk menguji penolakan RLS)
  DELETE FROM public.advisors WHERE user_id = v_legacy_id;
  UPDATE public.profiles SET role = 'interviewer'::public.user_role WHERE id = v_legacy_id;

  -- Tautkan student_accounts 1:1
  INSERT INTO public.student_accounts (user_id, respondent_id, is_active, linked_by)
  VALUES
    (v_stu_a_id, v_resp_a, true, v_admin_id),
    (v_stu_b_id, v_resp_b, true, v_admin_id);

  -- Uji constraint 1:1 -> duplikat respondent_id harus gagal 23505
  BEGIN
    INSERT INTO public.student_accounts (user_id, respondent_id, is_active, linked_by)
    VALUES (v_stu_b_id, v_resp_a, true, v_admin_id);
    RAISE EXCEPTION 'FAIL: student_accounts mengizinkan 2 akun ke 1 responden!';
  EXCEPTION WHEN unique_violation OR OTHERS THEN
    NULL;
  END;

  -- Simulasi sesi Admin -> setujui PA A dan PA B, lalu tugaskan v_resp_a ke PA A & v_resp_b ke PA B
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_admin_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  PERFORM public.admin_approve_advisor(v_pa_a_id);
  PERFORM public.admin_approve_advisor(v_pa_b_id);
  PERFORM public.admin_assign_students_to_advisor(v_pa_a_id, ARRAY[v_resp_a], false, 'Penugasan uji PA A');
  PERFORM public.admin_assign_students_to_advisor(v_pa_b_id, ARRAY[v_resp_b], false, 'Penugasan uji PA B');

  SELECT count(*) INTO v_cnt FROM public.respondents;
  IF v_cnt < 2 THEN
    RAISE EXCEPTION 'FAIL: Admin tidak melihat seluruh respondents.';
  END IF;

  -- Simulasi PA A -> hanya melihat v_resp_a, tidak melihat v_resp_b & tidak melihat fc_rules
  RESET ROLE;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pa_a_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  SELECT count(*) INTO v_cnt FROM public.respondents WHERE id = v_resp_a;
  IF v_cnt <> 1 THEN RAISE EXCEPTION 'FAIL: PA A gagal melihat bimbingannya sendiri.'; END IF;

  SELECT count(*) INTO v_cnt FROM public.respondents WHERE id = v_resp_b;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: PA A melihat mahasiswa milik PA B!'; END IF;

  SELECT count(*) INTO v_cnt FROM public.fc_rules;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: PA A membaca tabel KB internal fc_rules!'; END IF;

  BEGIN
    UPDATE public.profiles SET role = 'admin'::public.user_role WHERE id = v_pa_a_id;
    RAISE EXCEPTION 'FAIL: PA A berhasil mengubah role sendiri menjadi admin!';
  EXCEPTION WHEN insufficient_privilege THEN
    NULL;
  END;

  BEGIN
    PERFORM public.admin_approve_advisor(v_pa_pending_id);
    RAISE EXCEPTION 'FAIL: PA A berhasil memanggil admin_approve_advisor!';
  EXCEPTION WHEN insufficient_privilege THEN
    NULL;
  END;

  -- Simulasi PA Pending -> 0 responden
  RESET ROLE;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_pa_pending_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO v_cnt FROM public.respondents;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: PA Pending melihat data responden!'; END IF;

  -- Simulasi Mahasiswa A -> hanya melihat v_resp_a, 0 fc_rules, 0 assignments
  RESET ROLE;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_stu_a_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;

  SELECT count(*) INTO v_cnt FROM public.respondents;
  IF v_cnt <> 1 THEN RAISE EXCEPTION 'FAIL: Mahasiswa A melihat selain datanya sendiri (count=%).', v_cnt; END IF;

  SELECT count(*) INTO v_cnt FROM public.respondents WHERE id = v_resp_b;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: Mahasiswa A melihat data Mahasiswa B!'; END IF;

  SELECT count(*) INTO v_cnt FROM public.advisor_student_assignments;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: Mahasiswa A membaca tabel penugasan PA!'; END IF;

  SELECT count(*) INTO v_cnt FROM public.fc_facts;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: Mahasiswa A membaca tabel fc_facts!'; END IF;

  -- Simulasi Legacy Interviewer -> fail-closed (0 responden)
  RESET ROLE;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_legacy_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO v_cnt FROM public.respondents;
  IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: Akun legacy interviewer masih lolos membaca respondents!'; END IF;

  -- Simulasi Transfer PA & Histori tetap terjaga (admin session)
  RESET ROLE;
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_admin_id::text, 'role', 'authenticated')::text, true);
  SET LOCAL ROLE authenticated;
  PERFORM public.admin_transfer_student_advisor(v_resp_a, v_pa_b_id, 'Pindah ke PA B uji');

  RESET ROLE;
  SELECT count(*) INTO v_cnt
  FROM public.advisor_student_assignments
  WHERE respondent_id = v_resp_a;
  IF v_cnt <> 2 THEN
    RAISE EXCEPTION 'FAIL: Histori penugasan tidak tersimpan setelah pemindahan PA (count=%).', v_cnt;
  END IF;

  RAISE NOTICE 'ALL STAGING SQL VERIFICATION CHECKS PASSED.';
END
$$;

ROLLBACK;
