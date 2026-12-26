# AKADEMIKU — LAPORAN REDESIGN LOGIN & IMPLEMENTASI SPLASH SCREEN

**Tanggal:** 2026-12-26  
**Status Akhir:** `READY_WITH_LIMITATIONS`  
**Workspace:** `C:\Users\DD\Documents\Projects\AplikasiMobile\advisight`  

---

## 1. Ringkasan Perubahan

Halaman login dan alur pembuka (**Splash Screen**) **Akademiku** telah didesain ulang agar lebih sederhana, tenang, responsif, dan ramah pengguna tanpa mengubah arsitektur keamanan maupun logika autentikasi tiga role (`admin`, `advisor`, `student`):

1. **Satu Form Login Terpadu:** Segmented control manual (`Admin / PA` vs `Mahasiswa (NIM)`) dihapus sepenuhnya. Semua role masuk melalui satu field **Email atau NIM** dan **Kata Sandi**.
2. **Routing Autentikasi Otomatis Berbasis Backend:** Input yang mengandung `@` diarahkan ke autentikasi email/password Supabase (Admin & Dosen PA), sedangkan input non-email diperlakukan sebagai `String` (angka nol di depan maupun karakter alfanumerik tetap terjaga) dan diarahkan ke Edge Function `student-nim-login` (Mahasiswa). Role final tetap berasal dari backend/profil, bukan dari input pengguna.
3. **Pesan Kesalahan Aman (Anti-Enumeration):** Kesalahan kredensial dari kedua jalur dinormalisasi menjadi pesan tunggal `'Identitas atau kata sandi tidak valid.'`.
4. **Animasi Halus & Aksesibilitas:** Ditambahkan animasi staggered entrance pada logo, judul/tagline, kartu form, ambient background halus (berhenti selesai ~900 ms tanpa infinite loop), serta press feedback tombol `Masuk` yang menghormati pengaturan sistem *Reduce Motion*.
5. **Splash Screen & Penyelarasan Native Android:** Splash Screen menggunakan staggered entrance (~1,25 detik total) dengan transisi crossfade menuju `AuthGate`, serta menyelaraskan background `launch_background.xml` Android Light (`#F7F7F5`) dan Dark (`#171717`) agar tidak terjadi kilatan warna atau kedipan logo ganda.

---

## 2. File yang Diubah atau Ditambahkan

| File | Perubahan |
|---|---|
| `lib/features/auth/presentation/pages/login_screen.dart` | Redesign menyeluruh satu form login, penghapusan segmented control role, copy baru, dukungan **Ingat Saya** terpadu (tanpa menyimpan password), serta animasi entrance + micro-interaction tombol |
| `lib/features/auth/presentation/providers/auth_providers.dart` | Penambahan `LoginController.signInWithIdentifier` untuk entry point tunggal dan normalisasi pesan error anti-enumeration |
| `lib/core/validators/app_validators.dart` | Penambahan `AppValidators.loginIdentifier` (email atau NIM string tanpa mengasumsikan angka murni/integer) dan `AppValidators.unifiedLoginPassword` |
| `lib/core/errors/error_mapper.dart` | Pembaruan pesan `invalid login credentials` menjadi `'Identitas atau kata sandi tidak valid.'` |
| `lib/features/splash/presentation/pages/splash_screen.dart` | Pembaruan Splash Screen dengan animasi bertahap (Logo -> Nama `Akademiku` -> Tagline `Smarter Academic Guidance.`) dan dukungan Reduce Motion |
| `lib/app.dart` | Penambahan `AnimatedSwitcher` crossfade pada `_SplashAndAuthGate` dari `SplashScreen` ke `AuthGate` |
| `android/app/src/main/res/values/colors.xml` | Penambahan `launch_background` (`#F7F7F5`) mengikuti scaffold Light Mode |
| `android/app/src/main/res/values-night/colors.xml` | Baru — penambahan `launch_background` (`#171717`) mengikuti scaffold Dark Mode |
| `android/app/src/main/res/drawable/launch_background.xml` | Penggunaan `@color/launch_background` |
| `android/app/src/main/res/drawable-v21/launch_background.xml` | Penggunaan `@color/launch_background` |
| `test/widget/login_screen_test.dart` | Pembaruan & penambahan pengujian widget untuk unified login form, zero role selector, NIM leading zeros, alfanumerik NIM, Ingat Saya, Dark Mode 360x640, dan Reduce Motion |
| `test/widget/splash_and_shell_test.dart` | Penambahan pengujian `SplashScreen` Reduce Motion, Dark Mode, dan callback `onFinished` |
| `AKADEMIKU_LOGIN_SPLASH_REDESIGN_REPORT.md` | Laporan hasil pekerjaan ini |

---

## 3. Perubahan Desain Halaman Login

- **Area Identitas Atas:** Logo Akademiku (`AdvisightBrandMark(iconSize: 34, showWordmark: false)`), judul **`Akademiku`**, dan tagline **`Smarter Academic Guidance.`** dalam komposisi ringkas.
- **Satu Form Card Minimalis:**
  - Judul form: **`Selamat Datang di Akademiku`**
  - Subjudul: **`Masuk untuk melanjutkan.`**
  - Field 1: **`Email atau NIM`** (`hintText: 'Masukkan email atau NIM'`, ikon `Icons.person_outline_rounded`)
  - Field 2: **`Kata Sandi`** (`hintText: 'Masukkan kata sandi'`, ikon `Icons.lock_outline_rounded`, tombol show/hide password)
  - Opsi **`Ingat Saya`** yang hanya menyimpan identifier pada `SharedPreferences` (`advisight_remembered_identifier_v1`) dengan fallback baca dari key lama tanpa pernah menyimpan kata sandi.
  - Tombol utama penuh selebar form: **`Masuk`** dengan indikator loading halus (`Memverifikasi...`).
  - Catatan ringkas di bawah kartu: **`Belum memiliki akses? Hubungi Admin Akademiku.`** beserta tautan ringan **`Daftar sebagai Dosen PA`**.
- **Tema & Responsivitas:** Tetap menggunakan palet monokrom Light/Dark existing (`#F7F7F5` / `#171717`), mendukung toggle tema langsung di pojok kanan atas, dibungkus `SafeArea` + `SingleChildScrollView` sehingga keyboard tidak menutupi tombol Masuk dan bebas overflow di layar `360x640`.

---

## 4. Implementasi Login Tanpa Pemilihan Role

1. Pengguna memasukkan email atau NIM pada satu field (`_identifierController`).
2. `AppValidators.loginIdentifier` memvalidasi format:
   - Mengandung `@` -> validasi format email.
   - Tanpa `@` -> divalidasi sebagai identifier string (`^[A-Za-z0-9._-]{4,32}$`), mempertahankan nol di depan (`'012416001'`) dan karakter non-numerik (`'mhs-alpha.01'`).
3. `LoginController.signInWithIdentifier`:
   - Identifier dengan `@` memanggil `SignInAdvisorUseCase` (Supabase `signInWithPassword`).
   - Identifier tanpa `@` memanggil `AuthRepository.signInStudentWithNim` (Edge Function `student-nim-login`).
4. Kegagalan autentikasi kredensial dari jalur mana pun dipetakan oleh `_normalizeLoginFailureMessage` dan `ErrorMapper` menjadi `'Identitas atau kata sandi tidak valid.'`, sementara pesan blokir status akun (`ADVISOR_PENDING_APPROVAL`, `STUDENT_ACCOUNT_DISABLED`, `ROLE_UNSUPPORTED_FORBIDDEN`, atau rate limit `429`) tetap dijaga.

---

## 5. Penjelasan Routing Berdasarkan Role

Setelah autentikasi berhasil dan session Supabase terbentuk, `AuthGate` pada `lib/app.dart` membaca `currentAdvisorProvider` (hasil otorisasi & query profil backend `public.profiles` + status terkait):

| Kondisi Backend | Tujuan Routing |
|---|---|
| `profile == null` atau `profile.isUnsupportedRole` (`interviewer` / role tak dikenal) | Ditolak fail-closed (`Akses Akademiku Ditolak`) + tombol `Keluar` |
| `profile.isAdvisor && !profile.isApprovedAdvisor` (`PENDING` / `REJECTED` / `SUSPENDED`) | `AdvisorRegistrationStatusScreen` |
| `profile.isStudent` | `StudentPortalShellScreen` (Dashboard & portal khusus Mahasiswa) |
| `profile.isAdmin` atau PA `APPROVED` | `MainShellScreen` (Dashboard & tab sesuai role Admin atau Dosen PA) |

Saat logout atau timeout sesi berakhir, seluruh provider state antarmuka, pencarian, pilihan mahasiswa, dan cache di-invalidate melalui `_resetSessionState(ref)`.

---

## 6. Implementasi Splash Screen

- **Komposisi:** Background sesuai tema aktif, Logo Akademiku terpusat, teks **`Akademiku`**, tagline **`Smarter Academic Guidance.`**, subjudul singkat **`Intelligent Academic Advising System`**, dan progress bar tipis opsional.
- **Alur:** `SplashScreen` (durasi default `1250 ms`) -> crossfade `AnimatedSwitcher` (`280 ms`) -> `AuthGate` -> cek `authSessionStreamProvider` -> `LoginScreen` atau validasi profil backend ke dashboard role terkait.
- **Native Android Alignment:** `launch_background.xml` (`drawable` & `drawable-v21`) menunjuk ke `@color/launch_background` (`#F7F7F5` untuk siang dan `#171717` untuk malam) tanpa gambar bitmap duplikat agar tidak muncul logo berkedip dua kali atau kilatan putih saat aplikasi dibuka di mode gelap.

---

## 7. Animasi yang Ditambahkan

1. **Splash Screen (`SplashScreen`):**
   - Staggered `AnimationController` (`900 ms`): Logo fade-in + scale-up (`0.88 -> 1.0`), Judul `Akademiku` fade-in + slide-up ringan, Tagline fade-in.
2. **Halaman Login (`LoginScreen`):**
   - **Background Ambient:** Dua lingkaran monokrom sangat transparan (`alpha 0.03–0.06`) dengan fade-in halus pada pembukaan layar.
   - **Logo Entrance:** Fade-in + scale-up (`0.90 -> 1.0`, `Curves.easeOutCubic`).
   - **Header Staggered:** Nama & tagline fade-in + slide-up ringan (`Offset(0, 0.14)`).
   - **Form Card Entrance:** Fade-in + slide-up halus (`Offset(0, 0.05)`) yang hanya berjalan satu kali pada `didChangeDependencies`.
   - **Micro-interaction Tombol:** `AnimatedScale` (`0.985` saat ditekan, `110 ms`) + `AnimatedSwitcher` (`180 ms`) antara state siap dan loading.
3. **Aksesibilitas & Performa:** Seluruh `AnimationController` didispose di `dispose()`, tidak menggunakan loop animasi infinite, dan langsung melompat ke kondisi akhir apabila `MediaQuery.disableAnimationsOf(context)` aktif (*Reduce Motion*).

---

## 8. Hasil Flutter Analyze

Perintah: `flutter analyze --no-pub`  
Hasil: **`No issues found!`** (`ran in 11.4s`).

---

## 9. Hasil Flutter Test

Perintah: `flutter test --no-pub`  
Hasil: **`168/168 All tests passed!`**

*(Total test naik dari 166 menjadi 168 setelah penambahan uji Reduce Motion / Dark Mode / callback `SplashScreen` serta pengujian routing alfanumerik & 360x640 `LoginScreen`.)*

---

## 10. Authentication Regression yang Berhasil Diuji (Automated Widget & Integration Suite)

- Tidak ada pemilih role manual (`SegmentedButton`, tab, dropdown) pada `LoginScreen`.
- Satu field **`Email atau NIM`** menerima email (`dosen@kampus.ac.id`) ke jalur `signIn` dan menerima NIM (`012416001` dengan nol di depan serta `mhs-alpha.01` alfanumerik) ke jalur `signInStudentWithNim` sebagai `String`.
- Pesan kesalahan kredensial menampilkan `'Identitas atau kata sandi tidak valid.'` secara seragam.
- Opsi `Ingat Saya` menyimpan identifier tanpa pernah menyimpan kata sandi dan menghapusnya saat dinonaktifkan.
- `LoginScreen` & `SplashScreen` lulus uji Dark Mode, Reduce Motion, dan viewport sempit `360x640` tanpa overflow.
- Alur `SplashScreen -> LoginScreen -> Dashboard/Portal -> SignOut -> LoginScreen`, pemblokiran PA `PENDING`, isolasi portal Admin/PA/Mahasiswa, dan penolakan fail-closed role `legacy/unsupported` lulus pada integration & widget test.

---

## 11. Pengujian yang Belum Dapat Dilakukan

1. **Runtime Live Supabase / GoTrue / Deno Edge Function:** Pengujian autentikasi langsung terhadap proyek Supabase remote/lokal (`student-nim-login` dan akun Admin/PA live) tidak dilakukan dalam pengujian unit/widget terisolasi ini (sejalan dengan kebijakan zero touch Supabase Production dan penghentian lingkungan Deno/Docker lokal).
2. **Eksekusi APK pada Perangkat Android Nyata:** Sesuai batasan tahap ini (`flutter build apk` tidak dijalankan), pemeriksaan transisi visual native Android splash ke Flutter `SplashScreen` dan tampilan soft keyboard nyata pada perangkat fisik Android belum dijalankan.

---

## 12. Risiko atau Catatan yang Masih Tersisa

1. **Keyboard Android untuk NIM Alfanumerik:** Field `Email atau NIM` menggunakan `TextInputType.emailAddress` agar karakter `@` langsung tersedia bagi Admin/PA sambil tetap menerima angka/alfanumerik untuk NIM; kenyamanan pengetikan pada perangkat fisik disarankan dicek saat uji perangkat setelah build APK disetujui.
2. **Pengingat Lokal Lama:** Pengguna lama yang sebelumnya menyimpan NIM atau email melalui key lama (`advisight_remembered_email_v1` / `_nim_v1`) otomatis terbaca pada login pertama kali berkat mekanisme fallback sebelum disimpan pada `_kRememberedIdentifierKey`.
