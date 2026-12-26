-- ============================================================================
-- Migration 0009: Tighten Profile Name Update Policy (Admin & PA Only)
-- ============================================================================
-- Tujuan:
--   Membatasi pembaruan baris public.profiles pada client agar hanya Admin dan
--   Dosen PA yang dapat mengubah nama profil miliknya, sedangkan Mahasiswa tetap
--   read-only (view-only) terhadap profil responden/akademiknya.
-- Objek Database yang Terdampak:
--   - POLICY "profiles_update_own_or_admin" ON public.profiles
-- Ketergantungan:
--   - Migration 0001 s.d. 0008.
-- Dampak Terhadap Data Lama:
--   - ZERO DATA LOSS.
-- ============================================================================

DROP POLICY IF EXISTS "profiles_update_own_or_admin" ON public.profiles;

CREATE POLICY "profiles_update_own_or_admin"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (
    public.is_admin()
    OR (
      id = (SELECT auth.uid())
      AND role = 'advisor'::public.user_role
    )
  )
  WITH CHECK (
    public.is_admin()
    OR (
      id = (SELECT auth.uid())
      AND role = 'advisor'::public.user_role
    )
  );
