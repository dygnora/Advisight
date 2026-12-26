# Akademiku

**Intelligent Academic Advising System**  
*"Smarter Academic Guidance."*

Akademiku *(sebelumnya dikenal sebagai Advisight)* adalah aplikasi mobile Flutter berbasis **Sistem Pendukung Keputusan** dan **Sistem Pakar** untuk mendukung **Admin**, **Dosen Pembimbing Akademik (PA)**, dan **Mahasiswa** dalam menganalisis kondisi akademik, menetapkan prioritas pendampingan, mengidentifikasi indikasi permasalahan akademik, serta menyusun rekomendasi tindak lanjut secara terpadu.

Aplikasi ini tetap terpisah dari **AkademikQ** dan mengintegrasikan dua metode inferensi secara independen dan paralel:
1. **Fuzzy Tsukamoto** — menentukan skor dan kategori prioritas pendampingan akademik (27 aturan, threshold `35/65`).
2. **Forward Chaining** — mengidentifikasi indikasi permasalahan akademik serta rekomendasi tindakan pendampingan (`R01–R16`).

Sumber data responden berasal dari database Supabase **AkademikQ** melalui arsitektur multi-role berbasis RLS.

---

## Status Rilis Saat Ini (`v1.0.0` — Multi-Role Release)

- **Tiga Role Resmi Aplikasi:** `admin`, `advisor` (Dosen PA), dan `student` (Mahasiswa).
- **Penolakan Role Legacy / Tidak Dikenal (Fail-Closed):** Akun dengan role selain tiga role resmi (termasuk `interviewer`) otomatis ditolak (`ROLE_UNSUPPORTED_FORBIDDEN`) dan tidak diberikan akses ke shell aplikasi.
- **Isolasi Akses Backend & Aplikasi:** Penegakan kebijakan akses berbasis RLS Supabase, JWT, status persetujuan PA (`PENDING`, `APPROVED`, `REJECTED`, `SUSPENDED`), assignment mahasiswa per PA, dan keterkaitan 1:1 akun Mahasiswa ke responden AkademikQ.
- **Kebijakan Lingkungan (`ADVISIGHT_ENV`):** Variabel `.env` mempertahankan nama `ADVISIGHT_ENV` dan `applicationId` Android (`com.example.advisight`) demi kompatibilitas pembaruan instalasi APK.

---

## Fitur Utama

- **Splash Screen & Unified Login (`Supabase Auth` + Edge Functions):**
  - **Satu Form Masuk Terpadu:** Pengguna cukup mengisi **Email atau NIM** dan **Kata Sandi** tanpa pemilih role manual; opsi **Ingat Saya** hanya menyimpan identifier (tanpa menyimpan kata sandi).
  - **Routing Jalur Autentikasi Otomatis:** Email diarahkan ke Supabase Auth (`Admin`/`Dosen PA`), sedangkan NIM (`String`, mendukung nol di depan dan karakter alfanumerik non-email) diarahkan ke Edge Function `student-nim-login`.
  - **Keamanan Sesi & Aksesibilitas:** Pesan kesalahan anti-enumeration (`Identitas atau kata sandi tidak valid.`), **Login Timeout** yang dapat dikonfigurasi pada menu Profil, tema **Material 3 Light Mode & Dark Mode**, serta animasi yang menghormati *Reduce Motion*.
- **Manajemen Admin (`AdminManagementHubScreen`):**
  - **Akun PA:** Persetujuan/penolakan registrasi PA, nonaktifkan/aktifkan kembali, ubah kata sandi PA, serta hapus permanen PA dengan konfirmasi kata sandi Admin.
  - **Akun Mahasiswa:** Aktivasi akun mahasiswa tunggal maupun massal langsung dari daftar responden AkademikQ yang belum terhubung (username dan kata sandi awal menggunakan NIM), serta reset kata sandi mahasiswa.
  - **Penugasan PA:** Penugasan mahasiswa bimbingan per individu secara fleksibel lintas kelas/konsentrasi dengan filter akademik dan riwayat penugasan.
- **Registrasi Mandiri Dosen PA (`PaRegistrationScreen`):**
  - Pendaftaran akun Dosen PA dengan input NIDN dan verifikasi langsung oleh Admin tanpa langkah kode aktivasi email terpisah.
- **Portal Mahasiswa (`StudentPortalShellScreen`):**
  - Dashboard pribadi berisi metrik akademik, kelengkapan data, hasil analisis dan rekomendasi pribadi, pengingat non-blocking penggantian kata sandi awal NIM, serta perubahan kata sandi mandiri.
- **Integrasi Data AkademikQ & Parallel Inference (`RunAcademicAnalysisUseCase`):**
  - Menghitung skor **Self-Efficacy skala efektif `1.00–4.00`** lengkap dengan *reverse scoring* (`SelfEfficacyCalculator`); data tidak lengkap dipertahankan sebagai `null`.
  - Menjalankan **Fuzzy Tsukamoto** (27 aturan + kurva keanggotaan) dan **Forward Chaining** (`R01–R16`; `R17–R21` tetap tidak aktif) secara paralel dan terisolasi.
- **Laporan Analisis Terpadu & Ekspor PDF (`AcademicReportPdfBuilder`):**
  - Menyusun dokumen PDF A4 6 bagian profesional beridentitas **Akademiku** dengan font Roboto terbundel (`assets/fonts/`), rincian kurva keanggotaan, kesimpulan terpadu, dan pembagian file lewat `SharePlusPdfExporterImpl`.

---

## Arsitektur Sistem

Akademiku menggunakan **Feature-Based Clean Architecture** dengan **Riverpod 3.5.0** sebagai state management dan `Navigator` standar:

```text
AkademikQ + Multi-Role Supabase Backend (RLS & Edge Functions)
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
├── app.dart                         # Root Material 3 App, AuthGate, role routing, session timeout observer
├── main.dart                        # Entrypoint & inisialisasi SupabaseConfig
├── core/
│   ├── config/                      # AppEnvironmentConfig & SupabaseConfig
│   ├── constants/                   # AppConstants, AppUserRole, RouteConstants
│   ├── errors/                      # AppException, Failure, ErrorMapper
│   ├── network/                     # SupabaseService & Riverpod client provider
│   ├── security/                    # LoginTimeoutController & kebijakan timeout sesi
│   ├── theme/                       # Token warna monokrom (AdvisightColors) & AppTheme (Light/Dark)
│   ├── utils/                       # Formatters
│   ├── validators/                  # Validasi form login, registrasi PA, dan kata sandi
│   └── widgets/                     # AdvisightBrandMark, AdvisightFilterPill, komponen UI reusable
└── features/
    ├── splash/                      # SplashScreen beranimasi & penyelarasan native splash
    ├── auth/                        # LoginScreen terpadu, PaRegistrationScreen, AdvisorRegistrationStatusScreen, auth guard
    ├── admin/                       # AdminManagementHubScreen (Akun PA, Akun Mahasiswa, Penugasan PA)
    ├── dashboard/                   # MainShellScreen, DashboardScreen, ringkasan prioritas
    ├── students/                    # StudentListScreen, StudentDetailScreen, access policy
    ├── student_portal/              # StudentPortalShellScreen & manajemen kata sandi mandiri mahasiswa
    ├── fuzzy_tsukamoto/             # Engine, rule base (27 aturan), membership, defuzzifier
    ├── forward_chaining/            # Engine, evaluator, DefaultKnowledgeBase (R01–R16)
    ├── academic_analysis/           # Orchestrator paralel, ReportScreen, kurva inferensi, PDF builder/exporter
    └── profile/                     # ProfileSettingsScreen, ubah nama (Admin/PA), timeout, Dark Mode

supabase/
└── functions/
    ├── admin-delete-advisor/        # Penghapusan PA terverifikasi password Admin
    ├── admin-reset-user-password/   # Reset kata sandi PA & Mahasiswa oleh Admin
    ├── create-student-account/      # Aktivasi akun Mahasiswa berbasis NIM (tunggal/massal)
    ├── register-advisor/            # Registrasi mandiri Dosen PA
    ├── student-change-password/     # Penggantian kata sandi mandiri Mahasiswa
    └── student-nim-login/           # Autentikasi Mahasiswa berbasis NIM String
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
- **Universal Release APK** (mendukung semua arsitektur Android, ukuran ~62 MB dengan performa AOT):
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
flutter test --no-pub
```

Ringkasan cakupan uji otomatis (**168 tests** dalam direktori `test/`):
- Golden test kesesuaian engine **Fuzzy Tsukamoto** (`test/fixtures/akademikft_golden.json`) dan **Forward Chaining** (`test/fixtures/akademikfc_golden.json`).
- Validasi *Self-Efficacy Calculator*, *reverse scoring*, kesiapan data independen, dan *Parallel Inference Orchestrator*.
- Pengujian autentikasi terpadu (Email/NIM dengan nol di depan), fail-closed 3 role (`admin`, `advisor`, `student`), penolakan role `interviewer`, `LoginTimeoutController`, serta `Ingat Saya`.
- Pengujian hub manajemen Admin (`Akun PA`, `Akun Mahasiswa`, `Penugasan PA`), alur registrasi PA, dan isolasi `StudentPortalShellScreen`.
- Pengujian UI responsif (Light/Dark Mode & Reduce Motion), direktori, detail mahasiswa, dan pembuatan PDF multi-halaman.
