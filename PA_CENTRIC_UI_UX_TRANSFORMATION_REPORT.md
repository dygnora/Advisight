# PA-Centric UI/UX Transformation Report — Advisight

**Prinsip Utama:** *“The intelligence stays behind the scenes. The academic guidance takes center stage.”*  
**Workspace:** `c:/Users/DD/Documents/Projects/AplikasiMobile/advisight`  
**Tanggal Penyelesaian:** 16 Desember 2026  

---

## 1. Ringkasan Eksekutif

Transformasi UI/UX pada seluruh lapisan presentasi dan pembangkitan PDF **Advisight** telah diselesaikan tanpa menyentuh domain engine, logika perhitungan, maupun skema/akses database Supabase. Aplikasi kini menggunakan **Monochrome Design System** (Warm Off-White / Charcoal pada Light Mode dan Near-Black / Elevated Charcoal pada Dark Mode) di mana warna hanya digunakan untuk merepresentasikan **status akademik mahasiswa secara kontekstual** berdasarkan `PriorityCategory` dan status kelengkapan data.

Seluruh istilah teknis internal algoritma (seperti jargon `Fuzzy Tsukamoto`, `Forward Chaining`, kode rule `R01–R27`, alpha-predikat, fungsi keanggotaan, formula defuzzifikasi `Z*`, dan jejak Working Memory) disembunyikan dari alur utama Dosen Pembimbing Akademik (PA) dan dipindahkan ke layar diagnostik internal khusus pengembangan (`TechnicalDiagnosticsScreen`).

---

## 2. Desain Sistem Warna Monokrom & Status Kontekstual

### A. Fondasi Monokrom (`lib/core/theme/`)
- **[app_theme.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/theme/app_theme.dart):**
  - **Light Mode:** Scaffold `#F7F7F5`, Card/Surface `#FFFFFF`, Surface Secondary `#EEEEEC`, Border `#E2E2DF`, Ink Utama `#252525`, Ink Sekunder `#555555`, Muted `#A1A19D`.
  - **Dark Mode:** Scaffold `#171717`, Card `#242424`, Surface Secondary `#1F1F1D`, Border `#333330`, Ink Utama `#F0F0ED`, Ink Sekunder `#B8B8B3`.
- **[advisight_colors.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/theme/advisight_colors.dart):** `ThemeExtension` monokrom dengan token aksen netral dan status kontekstual lembut untuk mode terang dan gelap (termasuk token referensi netral dan dusty orange `#B98263` / `#F5EDE7` pada token palet).

### B. Pemetaan Warna Status Mahasiswa ([student_status_colors.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/theme/student_status_colors.dart))
`StudentStatusColorMapper.fromPriority(...)` memetakan ketat 3 tingkat `PriorityCategory` dari domain engine tanpa mengarang ambang 4-tingkat buatan:
- **`PriorityCategory.low` -> `Aman`:** Sage Green (`#718B78` accent, `#EDF2ED` soft background, `#364F3E` foreground pada Light; `#8AA490` / `#1D2720` / `#BFD4C4` pada Dark).
- **`PriorityCategory.medium` -> `Perlu Diperhatikan`:** Muted Yellow (`#B39A60` accent, `#F5F1E7` soft background, `#6B5726` foreground pada Light; `#C7AF76` / `#272217` / `#E2CFA0` pada Dark).
- **`PriorityCategory.high` -> `Prioritas Tinggi`:** Muted Rose (`#A96F70` accent, `#F4EAEA` soft background, `#733F40` foreground pada Light; `#C48A8B` / `#2B1E1F` / `#E6BCBD` pada Dark).
- **Incomplete / Belum Dianalisis / Gagal Evaluasi (`category == null` atau `evaluationFailed == true`):** Monochrome Gray (`#555555` foreground, `#EEEEEC` background pada Light; `#D2D2CE` / `#242424` pada Dark) dengan label eksplisit **`Data Belum Lengkap`**, **`Belum Dapat Dianalisis`**, atau badge ringkas **`Belum Dianalisis`** — **tidak pernah** ditampilkan hijau/`Aman`.

---

## 3. Perubahan Lapisan Presentasi & Komponen UI

### A. Brand, Shell, Auth & Shared Widgets
- **[advisight_brand_mark.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/widgets/advisight_brand_mark.dart):** Emblem monokrom (`#252525` Light / `#F0F0ED` Dark), menghilangkan gradien navy-teal dan drop shadow berwarna.
- **[status_badge.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/widgets/status_badge.dart) & [priority_badge.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/widgets/priority_badge.dart):** Menggunakan `StudentStatusColorMapper.fromPriority(...)` sehingga setiap status memadukan warna lembut, ikon, dan label teks PA-centric.
- **[environment_mode_banner.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/core/widgets/environment_mode_banner.dart):** Banner monokrom dengan pesan mode pengembangan/produksi fail-closed tetap utuh.
- **[splash_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/splash/presentation/pages/splash_screen.dart), [login_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/auth/presentation/pages/login_screen.dart), & [main_shell_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/dashboard/presentation/pages/main_shell_screen.dart):** Permukaan monokrom bersih tanpa gradien dekoratif dan subtitle AppBar adaptif (`Ringkasan Pendampingan`, `Direktori Mahasiswa`, `Profil & Pengaturan`).

### B. Dashboard & Direktori Mahasiswa
- **[dashboard_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/dashboard/presentation/pages/dashboard_screen.dart), [summary_stat_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/dashboard/presentation/widgets/summary_stat_card.dart), [priority_distribution_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/dashboard/presentation/widgets/priority_distribution_card.dart), & [student_preview_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/dashboard/presentation/widgets/student_preview_card.dart):**
  - Label distribusi PA-centric: `Distribusi Kebutuhan Pendampingan`, `Prioritas Tinggi: ...`, `Perlu Diperhatikan: ...`, `Aman: ...`, serta `Data Belum Lengkap: ...`.
  - Kartu preview mahasiswa menggunakan strip batas kiri berwarna kontekstual dan terminologi `Keyakinan Diri`.
- **[student_directory_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/students/presentation/widgets/student_directory_card.dart) & [student_list_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/students/presentation/pages/student_list_screen.dart):**
  - Kartu direktori menampilkan strip status kiri, avatar tint lembut kontekstual, maksimal 2 badge status ringkas (menghapus chip teknis `Fuzzy: Siap` & `Forward Chaining: Siap`), serta metrik inline `IPK`, `Kehadiran`, dan `Keyakinan Diri`.
- **[student_detail_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/students/presentation/pages/student_detail_screen.dart):**
  - `_ContextualStudentHeroCard` menggunakan latar/border/badge status kontekstual mahasiswa.
  - `_AnalysisBridgeCard` menampilkan interpretasi, maksimal 2 butir `Langkah Pendampingan Disarankan:`, dan tombol `Lihat Analisis Mahasiswa`.
  - `_AcademicMetricsCard` memakai progress bar hanya untuk nilai valid (nilai kosong tampil `Belum tersedia` tanpa koersi ke nol) dengan label `Keyakinan Diri Belajar (Skala 1–4)`.
  - `_IndependentReadinessSection` mengganti istilah teknis menjadi `Analisis Prioritas Pendampingan` dan `Analisis Permasalahan Akademik`.

### C. Laporan Analisis Terpadu & Ekspor PDF
- **[academic_analysis_report_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/pages/academic_analysis_report_screen.dart), [report_header_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/widgets/report_header_card.dart), [integrated_summary_section_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/widgets/integrated_summary_section_card.dart), [fuzzy_result_section_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/widgets/fuzzy_result_section_card.dart), & [forward_chaining_section_card.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/widgets/forward_chaining_section_card.dart):**
  - Menghilangkan `InferenceProcessDetailsCard`, kode rule `R01–R16`, badge `X Rule Aktif`, rumus `Z*`, dan detail fuzzifikasi/defuzzifikasi dari tampilan PA.
  - Memperbaiki overflow horizontal pada `_PriorityBandGauge` (`Row` anchor bar menggunakan `Expanded` + `TextOverflow.ellipsis`) yang terdeteksi saat uji widget layar `390x844`.
- **[academic_report_pdf_builder.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/data/services/academic_report_pdf_builder.dart):**
  - Menggunakan tata letak PDF monokrom dengan warna kontekstual pada cover & bagian prioritas melalui 6 bagian non-teknis: `1. Identitas Mahasiswa`, `2. Ringkasan Analisis Akademik`, `3. Indikator Akademik Utama`, `4. Kondisi & Prioritas Pendampingan`, `5. Indikasi Permasalahan & Rekomendasi Tindakan`, dan `6. Penutup & Catatan Etis`.
  - Menghapus lampiran tabel 27 aturan Fuzzy, formula `∑αᵢ` / `Z*`, kode rule, dan working memory trace dari PDF Dosen PA.

### D. Area Diagnostik Teknis Internal
- **[technical_diagnostics_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/academic_analysis/presentation/pages/technical_diagnostics_screen.dart) & [profile_settings_screen.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/lib/features/profile/presentation/pages/profile_settings_screen.dart):**
  - Tersedia hanya melalui tautan halus `Diagnostik Teknis Internal (Dev)` di `ProfileSettingsScreen` saat `envConfig.isDevelopment && isAdmin`.
  - Tidak muncul di navigasi utama (`MainShellScreen`), memblokir mode `production` dan akun non-admin (`Akses Diagnostik Dibatasi`), serta menampilkan konfigurasi non-rahasia (27 aturan Fuzzy, 16 aturan aktif FC `R01–R16`, dan `InferenceProcessDetailsCard` bila ada mahasiswa terpilih) tanpa kredensial.

---

## 4. Invarian Domain & Isolasi Kode Sumber Lama (Tidak Diubah)

- **Tidak diubah sama sekali:** mesin `Fuzzy Tsukamoto` (27 rule, fungsi keanggotaan, threshold, defuzzifikasi), `Forward Chaining` (`DefaultKnowledgeBase.simulationDraft` R01–R16), `SelfEfficacyCalculator`, `ValidateAcademicReadinessUseCase`, `RunAcademicAnalysisUseCase`, `IntegratedSummaryBuilder`, serta aturan Supabase/RLS/RPC/Admin-only auth guard.
- **Status 3 repositori referensi (`git status --short`):**
  - `akademikq`: CLEAN
  - `akademikft`: CLEAN
  - `akademikfc`: CLEAN

---

## 5. Cakupan Pengujian & Hasil Verifikasi

### A. Pembaruan & Penambahan Test Suite
- Diperbarui sesuai terminologi & struktur UI/PDF PA-centric:
  - [dashboard_and_shell_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/widget/dashboard_and_shell_test.dart)
  - [student_directory_and_detail_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/widget/student_directory_and_detail_test.dart)
  - [academic_analysis_report_screen_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/widget/academic_analysis_report_screen_test.dart)
  - [academic_report_pdf_builder_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/features/academic_analysis/academic_report_pdf_builder_test.dart)
- Ditambahkan test baru:
  - [student_status_colors_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/core/theme/student_status_colors_test.dart) — memverifikasi palet monokrom `AppTheme` Light/Dark serta pemetaan `StudentStatusColorMapper` (Sage Green `Aman`, Muted Yellow `Perlu Diperhatikan`, Muted Rose `Prioritas Tinggi`, serta Neutral Gray untuk `Data Belum Lengkap` / gagal / `null` agar tidak pernah hijau/`Aman`).
  - [technical_diagnostics_screen_test.dart](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/test/widget/technical_diagnostics_screen_test.dart) — memverifikasi pembatasan produksi & non-admin, tampilan 27 aturan Fuzzy & `R01–R16` di mode dev Admin tanpa bocoran kredensial, pembukaan via `ProfileSettingsScreen`, serta penyembunyian link di mode produksi.

### B. Hasil Perintah Verifikasi Terakhir (Setelah Edit Terakhir)
1. `dart format lib test` — 133 file diformat, exit code `0`.
2. `dart format --output=none --set-exit-if-changed lib test` — 133 file (`0 changed`), exit code `0`.
3. `flutter analyze --no-pub` — `No issues found! (ran in 76.2s)`, exit code `0`.
4. `flutter test --no-pub` — `00:44 +133: All tests passed!` (133/133 lulus, 0 gagal, 0 dilewati).
5. `flutter build apk --debug --dart-define-from-file=.env` — `Running Gradle task 'assembleDebug'... 63.3s`, `Built build\app\outputs\flutter-apk\app-debug.apk`, exit code `0`.
   - Artefak: `c:\Users\DD\Documents\Projects\AplikasiMobile\advisight\build\app\outputs\flutter-apk\app-debug.apk`
   - Ukuran: `216,327,768` bytes (~206.3 MiB)
   - Waktu tulis: `12/16/2026 5:59:48 PM`
