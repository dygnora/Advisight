-- ============================================================================
-- Migration 0006: PostgreSQL Permissions, Privileges, and Default ACL Hardening
-- ============================================================================
-- Tujuan:
--   1. Mencabut seluruh hak akses PUBLIC dan anon pada seluruh tabel, view,
--      sequence, helper function, dan RPC administrasi pada schema public.
--   2. Mengunci hak tulis langsung authenticated pada tabel sensitif
--      (advisors, student_accounts, advisor_student_assignments) dan view
--      v_respondent_research_data agar mutasi wajib melewati RPC / Edge Function.
--   3. Membatasi default privileges pada schema public agar objek baru tidak
--      lagi otomatis terpapar ke anon / PUBLIC.
--   4. MEMPERTAHANKAN 100% ACL eksisting pada dua RPC legacy:
--      - public.lookup_student_tsukamoto_by_nim(text)
--      - public.lookup_student_fc_by_nim(text)
-- Objek Database yang Terdampak:
--   - REVOKE/GRANT pada 22 tabel + v_respondent_research_data + sequences
--   - REVOKE/GRANT EXECUTE pada trigger, RLS helpers, dan 12 RPC baru
--   - ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
-- Ketergantungan:
--   - Migration 0001 sampai 0005.
-- Dampak Terhadap Data Lama:
--   - Aplikasi & data eksisting utuh (zero data loss).
--   - AkademikQ: tetap berjalan normal untuk Admin (authenticated + is_admin()).
--   - AkademikFT & AkademikFC: tetap berjalan normal (anon + authenticated)
--     karena kedua lookup_student_*_by_nim adalah SECURITY DEFINER milik
--     postgres dan hak EXECUTE keduanya TIDAK disentuh.
-- Risiko:
--   - Pastikan pemeriksaan baseline pg_default_acl dicatat sebelum dijalankan.
--   - ALTER DEFAULT PRIVILEGES hanya mengubah owner 'postgres'; apabila ada
--     objek masa depan dibuat oleh role lain (mis. supabase_admin), jalankan
--     GRANT/REVOKE eksplisit per migration.
-- Cara Memverifikasi Hasil:
--   - Cek relacl pada seluruh 22 tabel + view -> tidak ada privilege untuk anon.
--   - Cek proacl pada lookup_student_tsukamoto_by_nim & lookup_student_fc_by_nim
--     -> tetap mengandung anon=X dan authenticated=X.
--   - Panggil lookup_student_fc_by_nim / tsukamoto sebagai anon -> tetap bekerja.
--   - Query SELECT/INSERT langsung sebagai anon ke respondents / profiles -> gagal 42501.
-- Catatan Rollback Non-Destruktif:
--   - Kembalikan GRANT/REVOKE dari snapshot baseline grants_and_revokes.sql bila
--     terjadi masalah akses pada lingkungan staging.
-- ============================================================================

-- 1. Cabut seluruh akses PUBLIC & anon pada tabel, view, dan sequence public
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC, anon;

-- 2. Hapus privilege berbahaya (TRUNCATE, REFERENCES, TRIGGER) dari authenticated
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM authenticated;

-- 3. Kunci view v_respondent_research_data hanya untuk SELECT oleh authenticated & service_role
REVOKE ALL ON public.v_respondent_research_data FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.v_respondent_research_data TO authenticated, service_role;

-- 4. Kunci tabel multi-role baru: authenticated hanya SELECT (dikontrol RLS);
--    penulisan hanya lewat RPC SECURITY DEFINER atau Edge Function (service_role)
REVOKE INSERT, UPDATE, DELETE ON public.advisors FROM authenticated;
GRANT SELECT ON public.advisors TO authenticated;
GRANT ALL ON public.advisors TO service_role;

REVOKE INSERT, UPDATE, DELETE ON public.student_accounts FROM authenticated;
GRANT SELECT ON public.student_accounts TO authenticated;
GRANT ALL ON public.student_accounts TO service_role;

REVOKE INSERT, UPDATE, DELETE ON public.advisor_student_assignments FROM authenticated;
GRANT SELECT ON public.advisor_student_assignments TO authenticated;
GRANT ALL ON public.advisor_student_assignments TO service_role;

-- Pastikan profiles tidak memiliki INSERT/DELETE langsung oleh client authenticated
REVOKE INSERT, DELETE ON public.profiles FROM authenticated;
GRANT SELECT, UPDATE ON public.profiles TO authenticated;
GRANT ALL ON public.profiles TO service_role;

-- 5. Kunci privilege EXECUTE pada trigger functions (tidak perlu dipanggil client)
REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_profile_updates() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_advisor_profile_role() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_student_account_profile_role() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.lock_assessment_submission() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.validate_assessment_answer() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.validate_attendance_record() FROM PUBLIC, anon, authenticated;

-- 6. Kunci privilege EXECUTE helper RLS (hanya authenticated & service_role; anon diblokir)
REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_approved_advisor() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_approved_advisor() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_linked_active_student() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_linked_active_student() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.can_access_respondent(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_access_respondent(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_staff() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_staff() TO authenticated, service_role;

-- 7. Kunci privilege EXECUTE pada 12 RPC baru (anon & PUBLIC diblokir)
REVOKE ALL ON FUNCTION public.advisor_resubmit_registration(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.advisor_resubmit_registration(text, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_list_advisors() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_advisors() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_approve_advisor(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_approve_advisor(uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_reject_advisor(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_reject_advisor(uuid, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_set_advisor_status(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_advisor_status(uuid, text, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_list_unlinked_respondents() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_unlinked_respondents() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_list_student_accounts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_student_accounts() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_list_assignment_candidates() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_assignment_candidates() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_list_assignment_history(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_assignment_history(uuid, uuid) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_assign_students_to_advisor(uuid, uuid[], boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_assign_students_to_advisor(uuid, uuid[], boolean, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_transfer_student_advisor(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_transfer_student_advisor(uuid, uuid, text) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.admin_unassign_student_advisor(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_unassign_student_advisor(uuid, text) TO authenticated, service_role;

-- 8. Tighten default privileges untuk objek masa depan buatan postgres di schema public.
--    Catatan supabase_admin: pg_default_acl milik supabase_admin tidak diubah di
--    migration biasa karena role postgres pada Supabase Cloud bukan member
--    supabase_admin (perubahan FOR ROLE supabase_admin akan gagal 42501); seluruh
--    migration aplikasi berjalan di bawah role postgres dan mencabut ACL PUBLIC/anon.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLES FROM authenticated;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM PUBLIC, anon;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON FUNCTIONS FROM PUBLIC, anon, authenticated;

-- CATATAN PELESTARIAN LEGACY RPC:
--   lookup_student_tsukamoto_by_nim(text) dan lookup_student_fc_by_nim(text)
--   SENGAJA tidak diubah maupun dicabut hak aksesnya (tetap executable oleh
--   anon & authenticated demi kompatibilitas penuh AkademikFT dan AkademikFC).
