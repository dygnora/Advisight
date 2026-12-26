# Akademiku

**Intelligent Academic Advising System**  
*"Smarter Academic Guidance."*

Akademiku *(sebelumnya dikenal sebagai Advisight)* adalah aplikasi mobile Flutter berbasis **Sistem Pendukung Keputusan** dan **Sistem Pakar** untuk mendukung Admin, Dosen Pembimbing Akademik (PA), dan Mahasiswa dalam menganalisis kondisi akademik, menetapkan prioritas pendampingan, mengidentifikasi indikasi permasalahan akademik, serta menyusun rekomendasi tindak lanjut secara terpadu.

Aplikasi ini tetap terpisah dari **AkademikQ** dan mengintegrasikan dua metode inferensi secara independen dan paralel:
1. **Fuzzy Tsukamoto** — menentukan skor dan kategori prioritas pendampingan akademik (27 aturan, threshold 35/65).
2. **Forward Chaining** — mengidentifikasi indikasi permasalahan akademik serta rekomendasi tindakan pendampingan (`R01–R16`).

Sumber data responden berasal dari database Supabase **AkademikQ** melalui arsitektur multi-role berbasis RLS.

---

## Status Rilis Saat Ini (`v0.9.0-admin-only` — Pre-Release)

- **Mode Operasional Aplikasi:** **Admin-Only Read-Only** (`ADVISIGHT_ENV=development` untuk pengujian integrasi atas akun `admin` terdaftar).
- **Penolakan Role `interviewer` (Lapisan Aplikasi):** Akun `interviewer` *AkademikQ* otomatis ditolak dan di-*signOut* pada lapisan autentikasi serta *access policy* Flutter (`ROLE_INTERVIEWER_FORBIDDEN`).
- **Fail-Closed di Mode Produksi:** Saat `ADVISIGHT_ENV=production` diaktifkan sebelum kebijakan RLS multi-PA diterapkan di database, `FailClosedProductionPolicy` memblokir akses daftar mahasiswa secara otomatis (`ASSIGNED_ADVISOR_POLICY_MISSING`).
- **Catatan Keamanan Backend:** Pembatasan `interviewer` pada versi ini berjalan di sisi aplikasi Flutter; penegakan RLS backend untuk pemisahan Admin dan Dosen PA (`advisor`) merupakan fase migrasi database terpisah yang belum diaktifkan di produksi.

---

## Fitur Utama

- **Autentikasi Terkendali (`Supabase Auth`):**
  - Login menggunakan email & kata sandi akun terdaftar (tanpa login mahasiswa, tanpa registrasi publik, tanpa login NIM, dan tanpa *anonymous NIM lookup*).
  - Identitas antarmuka konsisten bertema Pembimbing Akademik dengan dukungan tema **Material 3 Light Mode & Dark Mode**.
- **Integrasi Data AkademikQ (Read-Only):**
  - Mengambil data mahasiswa, IPK, riwayat presensi (`attendance_records` / `attendance_semester_status`), instrumen aktif, serta jawaban *Self-Assessment Academic Self-Efficacy*.
  - Menghitung skor **Self-Efficacy skala efektif `1.00–4.00`** lengkap dengan *reverse scoring* (`SelfEfficacyCalculator`).
  - Data tidak lengkap dipertahankan sebagai belum lengkap (`null`), **tidak** pernah dipaksa menjadi `0`.
  - Validasi kesiapan data independen untuk masing-masing metode (`ValidateAcademicReadinessUseCase`).
- **Dashboard & Direktori Mahasiswa:**
  - Ringkasan kondisi mahasiswa, distribusi prioritas Fuzzy Tsukamoto, dan daftar perhatian utama.
  - Pencarian cepat berdasarkan **nama** atau **NIM** beserta 5 filter direktori independen.
  - Halaman detail mahasiswa dengan rincian metrik akademik dan status kesiapan analisis.
- **Parallel Inference Architecture (`RunAcademicAnalysisUseCase`):**
  - **Fuzzy Tsukamoto:** Menjalankan 27 aturan dengan fungsi keanggotaan dan defuzzifikasi sesuai baseline *AkademikFT*.
  - **Forward Chaining:** Menjalankan `DefaultKnowledgeBase.simulationDraft` v1.0 dengan aturan **R01–R16** (aturan R17–R21 yang membutuhkan input konsultasi terpandu tetap tidak aktif).
  - **Isolasi Kegagalan:** Ketidaklengkapan data atau kegagalan pada salah satu metode tidak menghapus hasil valid metode lainnya.
- **Laporan Analisis Terpadu & Ekspor PDF:**
  - Menampilkan ringkasan terpadu, hasil prioritas Fuzzy, indikasi & rekomendasi Forward Chaining, serta detail proses inferensi.
  - Menghasilkan file PDF A4 multi-halaman secara langsung dari `AcademicAnalysisReport` (`AcademicReportPdfBuilder`) menggunakan font Roboto terbundel (`assets/fonts/`) dan dibagikan via `SharePlusPdfExporterImpl`.

---

## Arsitektur Sistem

Akademiku menggunakan **Feature-Based Clean Architecture** dengan **Riverpod 3.5.0** sebagai state management dan `Navigator` standar:

```text
AkademikQ (Supabase DB — Read-Only)
        │
        ▼
StudentAcademicRepositoryImpl ──► SelfEfficacyCalculator (1.00–4.00)
        │                        ValidateAcademicReadinessUseCase
        ▼
RunAcademicAnalysisUseCase (Parallel Inference)
   ├──► EvaluateFuzzyTsukamotoUseCase  (27 Rules ──► Prioritas Pendampingan)
   └──► EvaluateForwardChainingUseCase (R01–R16  ──► Indikasi & Rekomendasi)
        │
        ▼
AcademicAnalysisReport ──► IntegratedSummaryBuilder & AcademicReportPdfBuilder (PDF)
```

### Struktur Direktori Utama

```text
lib/
├── app.dart                         # Root Material 3 App, AuthGate, navigasi
├── main.dart                        # Entrypoint & inisialisasi SupabaseConfig
├── core/
│   ├── config/                      # AppEnvironmentConfig & SupabaseConfig
│   ├── constants/                   # AppConstants, domain bounds, AdvisorBackendRole
│   ├── errors/                      # AppException, Failure, ErrorMapper
│   ├── network/                     # SupabaseService & Riverpod client provider
│   ├── theme/                       # Token warna monokrom (AdvisightColors) & AppTheme (Light/Dark)
│   └── widgets/                     # Komponen UI reusable & EnvironmentModeBanner
└── features/
    ├── splash/                      # SplashScreen
    ├── auth/                        # LoginScreen, AuthRemoteDataSource, admin_only_auth_guard
    ├── dashboard/                   # MainShellScreen, DashboardScreen, ringkasan prioritas
    ├── students/                    # StudentListScreen, StudentDetailScreen, access policy
    ├── fuzzy_tsukamoto/             # Engine, rule base (27 aturan), membership, defuzzifier
    ├── forward_chaining/            # Engine, evaluator, DefaultKnowledgeBase (R01–R16)
    ├── academic_analysis/           # Orchestrator paralel, ReportScreen, PDF builder/exporter
    └── profile/                     # ProfileSettingsScreen & pengaturan tema
```

---

## Teknologi & Dependensi

- **Flutter / Dart SDK:** `^3.13.4` (`pubspec.yaml` versi `1.0.0+1`)
- **State Management:** `flutter_riverpod: ^3.5.0`
- **Backend Client:** `supabase_flutter: ^2.18.4`
- **Local Preferences & Formatting:** `shared_preferences: ^2.5.6`, `intl: ^0.20.3`
- **PDF & File Sharing:** `pdf: ^3.13.1`, `path_provider: ^2.1.6`, `share_plus: ^13.3.1`
- **Font Terbundel:** Roboto (`Regular`, `Bold`, `Italic`, `BoldItalic` — Apache-2.0)

---

## Prasyarat & Konfigurasi Environment

1. Salin file template environment menjadi `.env` (file `.env` otomatis diabaikan oleh `.gitignore`):
   ```bash
   cp .env.example .env
   ```
2. Isi variabel berikut di `.env`:
   ```env
   SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
   SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
   ADVISIGHT_ENV=development
   ```
   > **Penting:** Hanya gunakan `SUPABASE_URL` dan `SUPABASE_ANON_KEY`. **Jangan pernah** memasukkan *Supabase Service Role Key* ke dalam `.env` atau source code aplikasi klien.

---

## Cara Menjalankan & Build APK

### Instalasi Dependensi
```bash
flutter pub get
```

### Menjalankan Aplikasi (Mode Debug dengan `.env`)
```bash
flutter run --dart-define-from-file=.env
```

### Build Android APK

- **Debug APK** (untuk debugging cepat):
  ```bash
  flutter build apk --debug --dart-define-from-file=.env
  ```
- **Universal Release APK** (mendukung semua arsitektur Android, ukuran lebih ramping ~55–70 MB dengan performa AOT):
  ```bash
  flutter build apk --release --dart-define-from-file=.env
  ```
- **Split-per-ABI Release APK** (file terpisah khusus `arm64-v8a`, `armeabi-v7a`, `x86_64`):
  ```bash
  flutter build apk --release --split-per-abi --dart-define-from-file=.env
  ```

> **Catatan Signing Release:** Pada `android/app/build.gradle.kts`, konfigurasi `buildTypes.release` masih menggunakan `debug` signing key untuk keperluan pengujian internal. Gunakan *release keystore* tersendiri sebelum distribusi produksi/Play Store.

---

## Pengujian & Verifikasi Kualitas

```bash
# 1. Static analysis
flutter analyze --no-pub

# 2. Verifikasi format kode Dart
dart format --output=none --set-exit-if-changed lib test

# 3. Menjalankan seluruh unit, widget, golden, dan integration tests
flutter test
```

Ringkasan cakupan uji otomatis (**125 tests** dalam direktori `test/`):
- Golden test kesesuaian engine **Fuzzy Tsukamoto** (`test/fixtures/akademikft_golden.json`) dan **Forward Chaining** (`test/fixtures/akademikfc_golden.json`).
- Validasi *Self-Efficacy Calculator*, *reverse scoring*, dan kesiapan data independen.
- Pengujian *Parallel Inference Orchestrator* & ketahanan isolasi kegagalan metode.
- Pengujian *Admin-only auth guard* (penolakan login & sesi `interviewer`) serta `FailClosedProductionPolicy`.
- Pengujian UI responsif (Light/Dark Mode), direktori, detail mahasiswa, dan pembuatan PDF multi-halaman.
