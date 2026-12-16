# Audit Akademik Menyeluruh — Rumus, Variabel, Domain, Himpunan Fuzzy, dan Parameter Fuzzy Tsukamoto (AkademikFT & Advisight)

**Tanggal Audit:** 2026-12-16  
**Mode Audit:** Strict Read-Only (Tanpa Perubahan Kode, Parameter, Rule Base, maupun Database)  
**Proyek yang Diaudit:**
- **AkademikFT:** `C:\Users\DD\Documents\Projects\AplikasiMobile\akademikft`
- **Advisight:** `C:\Users\DD\Documents\Projects\AplikasiMobile\advisight`
- **Sumber Data Referensi (Read-Only):** `C:\Users\DD\Documents\Projects\AplikasiMobile\akademikq` & arsip skema/view `03_DATABASE_METADATA/views.sql`, `01_DATABASE_DUMP/schema.sql`, `01_DATABASE_DUMP/data.sql`  

**Dokumen Terkait:**
- Matriks Parameter Excel: [FUZZY_PARAMETER_REFERENCE_MATRIX.xlsx](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/FUZZY_PARAMETER_REFERENCE_MATRIX.xlsx)
- Tinjauan Literatur Ilmiah: [FUZZY_LITERATURE_REVIEW.md](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/FUZZY_LITERATURE_REVIEW.md)

**Legenda Kategori Bukti (Bagian 3B):**
- **`IMPLEMENTED FACT`**: Nilai, rumus, atau perilaku ditemukan langsung pada source code aktual.
- **`DOCUMENTED JUSTIFICATION`**: Terdapat komentar/docstring/dokumen proyek atau regulasi yang menjelaskan dasar pemilihan nilai.
- **`LITERATURE SUPPORTED`**: Didukung oleh referensi ilmiah terverifikasi (dengan batasan yang dijelaskan jujur).
- **`EMPIRICAL JUSTIFICATION REQUIRED`**: Membutuhkan distribusi data empiris atau validasi ahli (Dosen PA / pakar psikometri).
- **`UNVERIFIED`**: Belum ditemukan bukti ilmiah atau dokumentasi yang memadai.

---

## 1. Ringkasan Implementasi Fuzzy Tsukamoto

**`IMPLEMENTED FACT`** Baik proyek **AkademikFT** maupun **Advisight** mengimplementasikan mesin inferensi **Fuzzy Tsukamoto** dalam bahasa Dart murni (*pure Dart*, terpisah dari Flutter UI dan Supabase query) dengan rumus matematis, parameter kurva, dua konsekuen monoton, 27 aturan kombinasi, ambang kategori output, serta 6 sub-rentang panduan pendampingan yang **identik secara numerik** (terverifikasi melewati 56 *golden test vectors* pada toleransi `1e-12`).

Perbandingan arsitektural antara kedua proyek:

| Aspek | AkademikFT (`akademikft`) | Advisight (`advisight`) | Status Paritas |
|---|---|---|---|
| **Entitas & Model** | `lib/domain/fuzzy/fuzzy_models.dart` (baris 1–167) | `lib/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart` (baris 1–270) | Identik + tambahan `FuzzyAnalysisOutcome` di Advisight |
| **Fungsi Keanggotaan** | `lib/domain/fuzzy/membership_function.dart` (baris 1–166) | `lib/features/fuzzy_tsukamoto/domain/functions/membership_function.dart` (baris 1–165) | Identik 100% |
| **Konfigurasi Parameter** | `lib/domain/fuzzy/tsukamoto_config.dart` (`TsukamotoConfig.simulationDraft`, `v1.0`) | `lib/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart` | Parameter identik; docstring `IMPORTANT SCIENTIFIC NOTE` di AkademikFT tidak disalin ke Advisight |
| **Basis 27 Aturan** | `TsukamotoConfig._buildSimulationRules()` (baris 126–159) | `TsukamotoRuleBase.buildDefault27Rules()` (`tsukamoto_rule_base.dart` baris 10–47) | Identik 100% |
| **Mesin Inferensi** | `TsukamotoEngine.evaluate()` (`tsukamoto_engine.dart` baris 14–120) | `TsukamotoEngine.evaluate()` (`tsukamoto_engine.dart` baris 18–113) + `TsukamotoDefuzzifier` (`tsukamoto_defuzzifier.dart` baris 22–51) | Logika & hasil numerik identik 100% |
| **Kalkulator Self-Efficacy** | `computeSelfEfficacyScore()` (`academic_data_repository.dart` baris 28–103) + RPC `lookup_student_tsukamoto_by_nim` | `SelfEfficacyCalculator.compute()` (`self_efficacy_calculator.dart` baris 43–139) | Identik + guard tipe/NaN lebih ketat di Advisight |
| **Orkestrasi & Validasi Kesiapan** | `_validateCandidate()` (`academic_data_repository.dart` baris 349–397) | `ValidateAcademicReadinessUseCase` & `EvaluateFuzzyTsukamotoUseCase` + `RunAcademicAnalysisUseCase` (paralel dengan Forward Chaining) | Persyaratan Fuzzy identik; Advisight memisahkan status readiness per metode |
| **Panduan Pendampingan** | `lib/domain/guidance/mentoring_guidance_helper.dart` (baris 1–415) | `lib/features/fuzzy_tsukamoto/domain/services/mentoring_guidance_helper.dart` (baris 1–396) | Identik 100%; Advisight selalu memanggil `isStudentAudience: false` |

**Temuan Dokumentasi Kritis (`IMPLEMENTED FACT`):**  
Pada `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` baris 31–35 dan 70–71 tertulis secara eksplisit:
> *"The default `[simulationDraft]` parameters, 27 rule consequents, and output thresholds are **PRELIMINARY SIMULATION VALUES ONLY**. They have **NOT been scientifically validated** by literature review or academic advisor (pakar) consultation."*

Meskipun demikian, pada baris 74 di kedua proyek nilai flag `isSimulationMode` disetel ke `false` dan `validationNote` menyatakan `"Konfigurasi model Fuzzy Tsukamoto aktif untuk penentuan prioritas pendampingan akademik."` Ketidaksesuaian ini penting dicatat agar peneliti tidak menganggap nilai `v1.0` sudah tervalidasi secara ilmiah hanya karena `isSimulationMode == false`.

---

## 2. Arsitektur dan Alur Perhitungan

Alur perhitungan ujung-ke-ujung (*end-to-end*) dari data mentah AkademikQ hingga skor akhir Fuzzy Tsukamoto di Advisight (dan perbandingannya dengan AkademikFT):

1. **Pengambilan Data Sumber (Supabase Read-Only):**
   - `SupabaseStudentAcademicRemoteDataSource.fetchAcademicRawBundle()` (`advisight/lib/features/students/data/datasources/student_academic_remote_datasource.dart` baris 38–60) mengambil `v_respondent_research_data`, `study_programs`, `concentrations`, `questions`, `answer_options`, dan `assessment_answers`.
   - Definisi view `public.v_respondent_research_data` (`03_DATABASE_METADATA/views.sql` baris 5–36):
     - `gpa` berasal dari `assessment_submissions.gpa` (1 submission per respondent via `UNIQUE (respondent_id)`).
     - `completed_semesters` menghitung jumlah semester pada `attendance_semester_status` dengan `status = 'COMPLETE'`.
     - `attendance_average` bernilai `AVG(ar.attendance_score)` dari seluruh baris `attendance_records` milik mahasiswa **hanya jika `completed_semesters = 4`**, dan bernilai **`NULL`** jika `completed_semesters <> 4`.
2. **Perhitungan Skor Academic Self-Efficacy (`SelfEfficacyCalculator.compute` / `computeSelfEfficacyScore`):**
   - Mengambil seluruh pertanyaan aktif (`is_active == true`, atau default `true` bila null) pada `instrument_id` terkait.
   - Menghitung `minScore` dan `maxScore` dari `answer_options.score_value` untuk instrumen tersebut (`1.0` dan `4.0` pada instrumen TIASS aktif).
   - Untuk setiap item aktif yang terjawab (`rawScore != null`), jika `is_reverse_scored == true`, skor efektif = `(maxScore + minScore) - rawScore`; jika `false`, skor efektif = `rawScore`.
   - Skor akhir adalah rata-rata aritmetika skala efektif `1.00–4.00`: $\text{averageScore} = \frac{\sum \text{effective}}{\text{answeredCount}}$ (`null` bila `answeredCount == 0`). Nilai kosong/null **tidak pernah** diubah menjadi `0`.
3. **Validasi Kesiapan Data (`ValidateAcademicReadinessUseCase`):**
   - Memeriksa `MethodInputSpecification.fuzzyDefault`:
     - `assessmentStatus` harus `SUBMITTED` atau `LOCKED`.
     - `gpa` non-null, finite, dan $0.00 \le \text{gpa} \le 4.00$.
     - `attendanceCompletionStatus == COMPLETE`, `completedSemesters >= 4`, serta `attendanceAverage` non-null, finite, dan $0.0 \le \text{attendanceAverage} \le 100.0$.
     - `totalActiveQuestionsCount > 0`, `answeredQuestionsCount >= totalActiveQuestionsCount`, serta `selfEfficacyScore` non-null, finite, dan $1.00 \le \text{selfEfficacyScore} \le 4.00$.
   - Jika tidak siap, engine **tidak dijalankan** dan dikembalikan `FuzzyAnalysisOutcome.incompleteData`.
4. **Orkestrasi Paralel (`RunAcademicAnalysisUseCase`):**
   - `advisight/lib/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart` baris 48–58 menjalankan `EvaluateFuzzyTsukamotoUseCase` dan `EvaluateForwardChainingUseCase` secara konkuren dan independen tanpa saling bertukar output.
5. **Mesin Inferensi (`TsukamotoEngine.evaluate`):**
   - Validasi domain input (`_validateInput`, melempar `ArgumentError` bila di luar domain atau `NaN`/`Infinity`).
   - **Fuzzifikasi:** menghitung $\mu_{\text{Rendah}}, \mu_{\text{Sedang}}, \mu_{\text{Tinggi}}$ untuk ketiga variabel.
   - **Inferensi 27 Aturan:** menghitung $\alpha_i = \min(\mu_{\text{IPK}}, \mu_{\text{Kehadiran}}, \mu_{\text{SE}})$ dan invers monoton $z_i$ untuk tiap aturan $i = 1 \dots 27$.
   - **Defuzzifikasi (`TsukamotoDefuzzifier.defuzzify`):** menghitung $Z^* = \frac{\sum \alpha_i z_i}{\sum \alpha_i}$ dengan penjagaan eksplisit bila $\sum \alpha_i \le 0$ (`TsukamotoStatus.noActiveRules`, `finalScore = null`).
   - **Klasifikasi Output (`OutputThresholds.classify`):** memetakan $Z^*$ ke `Rendah`, `Sedang`, atau `Tinggi`.
6. **Interpretasi & Panduan (`MentoringGuidanceHelper.build`):**
   - Memetakan $Z^*$ ke 6 sub-rentang teks saran pendampingan PA (tidak mengubah nilai $Z^*$).

---

## 3. Daftar Variabel Input

| Informasi | Variabel 1: Kehadiran Mahasiswa | Variabel 2: IPK Mahasiswa | Variabel 3: Academic Self-Efficacy |
|---|---|---|---|
| **Nama Teknis** | `attendance` (`attendanceAverage`) | `gpa` | `selfEfficacy` (`selfEfficacyScore`) |
| **Nama Akademik / UI** | Rata-rata Kehadiran (`Kehadiran`) | Indeks Prestasi Kumulatif (`IPK`) | Academic Self-Efficacy (`Keyakinan Diri Belajar`) |
| **Peran** | Input fuzzy (`TsukamotoConfig.attendanceSets`) | Input fuzzy (`TsukamotoConfig.gpaSets`) | Input fuzzy (`TsukamotoConfig.selfEfficacySets`) |
| **Domain** | `[0.0, 100.0]` (`double`) | `[0.00, 4.00]` (`double`) | `[1.00, 4.00]` (`double`) |
| **Satuan / Skala** | Persentase (`%`) rata-rata kehadiran mata kuliah semester 1–4 | Skala Indeks Prestasi Kumulatif perguruan tinggi (0–4) | Rata-rata skor efektif skala Likert 1–4 (`STS=1` s.d. `SS=4`) |
| **Nilai Minimum** | `0.0` (`AppConstants.minAttendanceScore`) | `0.00` (`AppConstants.minGpa`) | `1.00` (`AppConstants.minSelfEfficacy`) |
| **Nilai Maksimum** | `100.0` (`AppConstants.maxAttendanceScore`) | `4.00` (`AppConstants.maxGpa`) | `4.00` (`AppConstants.maxSelfEfficacy`) |
| **Sumber Data** | `public.v_respondent_research_data.attendance_average` (agregat `AVG(attendance_score)` dari `attendance_records` saat 4 semester `COMPLETE`) | `public.v_respondent_research_data.gpa` (dari `assessment_submissions.gpa` berstatus `SUBMITTED`/`LOCKED`) | Hitungan dari `assessment_answers`, `questions` aktif (`is_active=true`), dan `answer_options.score_value` untuk `assessment_submission_id` & `instrument_id` |
| **Normalisasi Sebelum Fuzzifikasi** | **Tidak ada.** Nilai desimal asli dari database langsung masuk ke `FuzzyInput.attendance` tanpa konversi atau pembulatan. | **Tidak ada.** Nilai asli dari database langsung masuk ke `FuzzyInput.gpa` tanpa konversi atau pembulatan. | **Tidak ada normalisasi 0–100.** Hanya dilakukan rata-rata aritmetika skala efektif 1–4 (dengan reverse scoring `(maxScore + minScore) - rawScore` bila `is_reverse_scored == true`). |
| **Validasi** | Wajib `attendanceCompletionStatus == COMPLETE`, `completedSemesters >= 4`, non-null, `isFinite`, $0 \le x \le 100$. Di engine `_validateInput` melempar `ArgumentError`. | Wajib status `SUBMITTED`/`LOCKED`, non-null, `isFinite`, $0.00 \le x \le 4.00$. Di engine `_validateInput` melempar `ArgumentError`. | Wajib `totalActiveQuestionsCount > 0`, semua butir aktif terjawab, non-null, `isFinite`, $1.00 \le x \le 4.00$ (secara eksplisit menolak skala 0–100, terverifikasi di unit test). |
| **Dasar Pemilihan** | **LITERATURE SUPPORTED:** Credé et al. (2010) [DOI: 10.3102/0034654310362998] & aturan syarat UAS 75%. | **LITERATURE SUPPORTED:** Permendikbudristek No. 53 Tahun 2023 & Richardson et al. (2012) [DOI: 10.1037/a0026838]. | **LITERATURE SUPPORTED:** Bandura (1997), Zajacova et al. (2005), & TIASS Darmayanti et al. (2024) [DOI: 10.14710/jp.23.2.154-175]. |

**Bukti Tambahan Terkait Jalur Data AkademikQ (`IMPLEMENTED FACT`):**
- Pada `01_DATABASE_DUMP/schema.sql` baris 261 & 264, database menegakkan `CHECK (gpa >= 0 AND gpa <= 4)` pada `assessment_submissions` dan `CHECK (attendance_score >= 0 AND attendance_score <= 100)` pada `attendance_records`.
- Pada `01_DATABASE_DUMP/data.sql` baris 189–215, instrumen aktif adalah *"Kuesioner Self-Assessment Akademik Mahasiswa (Adaptasi TIASS)"* v1.0 dengan 16 butir aktif (4 dimensi × 4 butir), seluruhnya `is_reverse_scored = FALSE`, dan opsi skor Likert `1, 2, 3, 4`.
- Pembulatan pada `AppFormatters` (`gpa.toStringAsFixed(2)`, `att.toStringAsFixed(1)`, `se.toStringAsFixed(2)`) **hanya terjadi pada lapisan tampilan UI/PDF**, tidak pernah memodifikasi input `double` yang masuk ke `TsukamotoEngine`.

---

## 4. Domain Setiap Variabel

| Variabel | Peran | Domain Aktual (`IMPLEMENTED FACT`) | Constraint Database (`schema.sql`) | Guard Aplikasi & Engine |
|---|---|---|---|---|
| `gpa` (IPK) | Input | `[0.00, 4.00]` | `CHECK (gpa >= 0 AND gpa <= 4)` | `AppConstants.minGpa=0.00`, `maxGpa=4.00`; `_validateInput`: `isFinite && >= 0.0 && <= 4.0` |
| `attendance` (Kehadiran) | Input | `[0.0, 100.0]` (%) | `CHECK (attendance_score >= 0 AND attendance_score <= 100)` | `AppConstants.minAttendanceScore=0.0`, `maxAttendanceScore=100.0`; `_validateInput`: `isFinite && >= 0.0 && <= 100.0` |
| `selfEfficacy` (Self-Efficacy) | Input | `[1.00, 4.00]` | `answer_options.score_value` bernilai `{1, 2, 3, 4}`; `instruments.scale_count > 0` | `AppConstants.minSelfEfficacy=1.00`, `maxSelfEfficacy=4.00`; `_validateInput`: `isFinite && >= 1.0 && <= 4.0` |
| Derajat Keanggotaan ($\mu$, $\alpha_i$) | Antara | `[0.0, 1.0]` | N/A | Dijamin oleh piecewise functions & `.clamp(0.0, 1.0)` di `invert()` |
| Skor Prioritas ($z_i$, $Z^*$) | Output | `[0.0, 100.0]` (`Prioritas Rendah` `[0, 50]`, `Prioritas Tinggi` `[50, 100]`) | N/A | `AppConstants.minPriorityScore=0.0`, `maxPriorityScore=100.0` (`akademikft`) |

---

## 5. Himpunan Fuzzy Setiap Variabel

Setiap variabel input memiliki **3 himpunan fuzzy** dengan label linguistik `Rendah` (`FuzzyLevel.low`), `Sedang` (`FuzzyLevel.medium`), dan `Tinggi` (`FuzzyLevel.high`). Di luar domain input `[min, max]`, pemanggil melalui `TsukamotoEngine.evaluate()` ditolak oleh `_validateInput()` (`ArgumentError`), namun apabila method `.evaluate(x)` pada kelas kurva dipanggil langsung di luar engine, `LeftShoulderMF` tetap mengembalikan `1.0` untuk $x \le \text{flatEnd}$ dan `0.0` untuk $x \ge \text{zeroStart}$, `TriangularMF` mengembalikan `0.0` untuk $x \le \text{left}$ atau $x \ge \text{right}$, serta `RightShoulderMF` mengembalikan `0.0` untuk $x \le \text{zeroEnd}$ dan `1.0` untuk $x \ge \text{flatStart}$.

### 5.1. Variabel Input 1: Kehadiran Mahasiswa (`attendanceSets`)
*Sumber kode:* `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` (baris 88–94), `advisight/lib/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart` (baris 83–89).

| Variabel | Himpunan | Jenis fungsi | Parameter | Batas bawah | Batas atas |
|---|---|---|---|---:|---:|
| Kehadiran | Rendah (`low`) | `LeftShoulderMF` (Bahu Kiri / Linear Turun) | `flatEnd = 55.0`, `zeroStart = 75.0` | `0.0` | `75.0` (support `[0.0, 75.0)`) |
| Kehadiran | Sedang (`medium`) | `TriangularMF` (Segitiga) | `left = 65.0`, `peak = 77.5`, `right = 90.0` | `65.0` | `90.0` (support `(65.0, 90.0)`) |
| Kehadiran | Tinggi (`high`) | `RightShoulderMF` (Bahu Kanan / Linear Naik) | `zeroEnd = 80.0`, `flatStart = 95.0` | `80.0` | `100.0` (support `(80.0, 100.0]`) |

**Tabel Titik Batas, Transisi, Persimpangan, dan Nilai Keanggotaan — Kehadiran:**

| Titik Kritis ($x$) | Keterangan Titik | $\mu_{\text{Rendah}}(x)$ | $\mu_{\text{Sedang}}(x)$ | $\mu_{\text{Tinggi}}(x)$ | $\sum \mu(x)$ |
|---:|---|---:|---:|---:|---:|
| `0.0` | Batas minimum domain | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `55.0` | Akhir plateau datar `Rendah` (`flatEnd`) | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `65.0` | Titik awal support `Sedang` (`left`) | `0.5000` | `0.0000` | `0.0000` | `0.5000` |
| `68.8462` | Titik silang $\mu_{\text{Rendah}} = \mu_{\text{Sedang}}$ | `0.3077` | `0.3077` | `0.0000` | `0.6154` |
| `75.0` | Akhir support `Rendah` (`zeroStart`, ambang UAS) | `0.0000` | `0.8000` | `0.0000` | `0.8000` |
| `77.5` | Titik puncak `Sedang` (`peak`) | `0.0000` | `1.0000` | `0.0000` | `1.0000` |
| `80.0` | Titik awal support `Tinggi` (`zeroEnd`) | `0.0000` | `0.8000` | `0.0000` | `0.8000` |
| `85.4545` | Titik silang $\mu_{\text{Sedang}} = \mu_{\text{Tinggi}}$ | `0.0000` | `0.3636` | `0.3636` | `0.7273` |
| `90.0` | Akhir support `Sedang` (`right`) | `0.0000` | `0.0000` | `0.6667` | `0.6667` |
| `95.0` | Awal plateau datar `Tinggi` (`flatStart`) | `0.0000` | `0.0000` | `1.0000` | `1.0000` |
| `100.0` | Batas maksimum domain | `0.0000` | `0.0000` | `1.0000` | `1.0000` |

*Catatan zona overlap Kehadiran:* Overlap `Rendah–Sedang` berada pada interval terbuka `(65.0, 75.0)` (lebar `10.0` poin = `10%` dari rentang `100.0`); overlap `Sedang–Tinggi` berada pada `(80.0, 90.0)` (lebar `10.0` poin = `10%`). Nilai minimum $\sum \mu(x)$ adalah `0.5000` tepat di `x = 65.0`.

### 5.2. Variabel Input 2: IPK Mahasiswa (`gpaSets`)
*Sumber kode:* `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` (baris 81–87), `advisight/lib/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart` (baris 76–82).

| Variabel | Himpunan | Jenis fungsi | Parameter | Batas bawah | Batas atas |
|---|---|---|---|---:|---:|
| IPK | Rendah (`low`) | `LeftShoulderMF` (Bahu Kiri / Linear Turun) | `flatEnd = 2.00`, `zeroStart = 2.75` | `0.00` | `2.75` (support `[0.00, 2.75)`) |
| IPK | Sedang (`medium`) | `TriangularMF` (Segitiga) | `left = 2.35`, `peak = 2.95`, `right = 3.50` | `2.35` | `3.50` (support `(2.35, 3.50)`) |
| IPK | Tinggi (`high`) | `RightShoulderMF` (Bahu Kanan / Linear Naik) | `zeroEnd = 3.10`, `flatStart = 3.60` | `3.10` | `4.00` (support `(3.10, 4.00]`) |

**Tabel Titik Batas, Transisi, Persimpangan, dan Nilai Keanggotaan — IPK:**

| Titik Kritis ($x$) | Keterangan Titik | $\mu_{\text{Rendah}}(x)$ | $\mu_{\text{Sedang}}(x)$ | $\mu_{\text{Tinggi}}(x)$ | $\sum \mu(x)$ |
|---:|---|---:|---:|---:|---:|
| `0.00` | Batas minimum domain | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `2.00` | Akhir plateau datar `Rendah` (`flatEnd`) | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `2.35` | Titik awal support `Sedang` (`left`) | `0.5333` | `0.0000` | `0.0000` | `0.5333` |
| `2.5278` | Titik silang $\mu_{\text{Rendah}} = \mu_{\text{Sedang}}$ | `0.2963` | `0.2963` | `0.0000` | `0.5926` |
| `2.75` | Akhir support `Rendah` (`zeroStart`) | `0.0000` | `0.6667` | `0.0000` | `0.6667` |
| `2.95` | Titik puncak `Sedang` (`peak`) | `0.0000` | `1.0000` | `0.0000` | `1.0000` |
| `3.10` | Titik awal support `Tinggi` (`zeroEnd`) | `0.0000` | `0.7273` | `0.0000` | `0.7273` |
| `3.2905` | Titik silang $\mu_{\text{Sedang}} = \mu_{\text{Tinggi}}$ | `0.0000` | `0.3810` | `0.3810` | `0.7619` |
| `3.50` | Akhir support `Sedang` (`right`) | `0.0000` | `0.0000` | `0.8000` | `0.8000` |
| `3.60` | Awal plateau datar `Tinggi` (`flatStart`) | `0.0000` | `0.0000` | `1.0000` | `1.0000` |
| `4.00` | Batas maksimum domain | `0.0000` | `0.0000` | `1.0000` | `1.0000` |

*Catatan zona overlap IPK:* Overlap `Rendah–Sedang` berada pada `(2.35, 2.75)` (lebar `0.40` = `10%` dari skala `4.00`); overlap `Sedang–Tinggi` berada pada `(3.10, 3.50)` (lebar `0.40` = `10%`). Nilai minimum $\sum \mu(x)$ adalah `0.5333` tepat di `x = 2.35`.

### 5.3. Variabel Input 3: Academic Self-Efficacy (`selfEfficacySets`)
*Sumber kode:* `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` (baris 95–101), `advisight/lib/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart` (baris 90–96).

| Variabel | Himpunan | Jenis fungsi | Parameter | Batas bawah | Batas atas |
|---|---|---|---|---:|---:|
| Academic Self-Efficacy | Rendah (`low`) | `LeftShoulderMF` (Bahu Kiri / Linear Turun) | `flatEnd = 1.75`, `zeroStart = 2.50` | `1.00` | `2.50` (support `[1.00, 2.50)`) |
| Academic Self-Efficacy | Sedang (`medium`) | `TriangularMF` (Segitiga) | `left = 2.20`, `peak = 2.75`, `right = 3.25` | `2.20` | `3.25` (support `(2.20, 3.25)`) |
| Academic Self-Efficacy | Tinggi (`high`) | `RightShoulderMF` (Bahu Kanan / Linear Naik) | `zeroEnd = 2.95`, `flatStart = 3.40` | `2.95` | `4.00` (support `(2.95, 4.00]`) |

**Tabel Titik Batas, Transisi, Persimpangan, dan Nilai Keanggotaan — Academic Self-Efficacy:**

| Titik Kritis ($x$) | Keterangan Titik | $\mu_{\text{Rendah}}(x)$ | $\mu_{\text{Sedang}}(x)$ | $\mu_{\text{Tinggi}}(x)$ | $\sum \mu(x)$ |
|---:|---|---:|---:|---:|---:|
| `1.00` | Batas minimum domain | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `1.75` | Akhir plateau datar `Rendah` (`flatEnd`) | `1.0000` | `0.0000` | `0.0000` | `1.0000` |
| `2.20` | Titik awal support `Sedang` (`left`) | `0.4000` | `0.0000` | `0.0000` | `0.4000` |
| `2.3269` | Titik silang $\mu_{\text{Rendah}} = \mu_{\text{Sedang}}$ | `0.2308` | `0.2308` | `0.0000` | `0.4615` |
| `2.50` | Akhir support `Rendah` (`zeroStart`) | `0.0000` | `0.5455` | `0.0000` | `0.5455` |
| `2.75` | Titik puncak `Sedang` (`peak`) | `0.0000` | `1.0000` | `0.0000` | `1.0000` |
| `2.95` | Titik awal support `Tinggi` (`zeroEnd`) | `0.0000` | `0.6000` | `0.0000` | `0.6000` |
| `3.0921` | Titik silang $\mu_{\text{Sedang}} = \mu_{\text{Tinggi}}$ | `0.0000` | `0.3158` | `0.3158` | `0.6316` |
| `3.25` | Akhir support `Sedang` (`right`) | `0.0000` | `0.0000` | `0.6667` | `0.6667` |
| `3.40` | Awal plateau datar `Tinggi` (`flatStart`) | `0.0000` | `0.0000` | `1.0000` | `1.0000` |
| `4.00` | Batas maksimum domain | `0.0000` | `0.0000` | `1.0000` | `1.0000` |

*Catatan zona overlap Self-Efficacy:* Overlap `Rendah–Sedang` berada pada `(2.20, 2.50)` (lebar `0.30` = `10%` dari rentang skala $4.00 - 1.00 = 3.00$); overlap `Sedang–Tinggi` berada pada `(2.95, 3.25)` (lebar `0.30` = `10%`). Nilai minimum $\sum \mu(x)$ adalah `0.4000` tepat di `x = 2.20`.

---

## 6. Rumus Fungsi Keanggotaan

Seluruh rumus berikut terverifikasi identik di `akademikft/lib/domain/fuzzy/membership_function.dart` dan `advisight/lib/features/fuzzy_tsukamoto/domain/functions/membership_function.dart`.

### 6.1. `LeftShoulderMF` (Bahu Kiri / Linear Turun)
*Lokasi kode:* `membership_function.dart` baris 11–30 (syarat konstruktor: `zeroStart > flatEnd`). Notasi: $a = \text{flatEnd}$, $b = \text{zeroStart}$.

$$\mu(x) = \begin{cases} 1, & \text{jika } x \le a \\ \dfrac{b - x}{b - a}, & \text{jika } a < x < b \\ 0, & \text{jika } x \ge b \end{cases}$$

### 6.2. `RightShoulderMF` (Bahu Kanan / Linear Naik)
*Lokasi kode:* `membership_function.dart` baris 32–49 (syarat konstruktor: `flatStart > zeroEnd`). Notasi: $a = \text{zeroEnd}$, $b = \text{flatStart}$.

$$\mu(x) = \begin{cases} 0, & \text{jika } x \le a \\ \dfrac{x - a}{b - a}, & \text{jika } a < x < b \\ 1, & \text{jika } x \ge b \end{cases}$$

### 6.3. `TriangularMF` (Segitiga)
*Lokasi kode:* `membership_function.dart` baris 52–76 (syarat konstruktor: `left < peak < right`). Notasi: $a = \text{left}$, $b = \text{peak}$, $c = \text{right}$.

$$\mu(x) = \begin{cases} 0, & \text{jika } x \le a \text{ atau } x \ge c \\ 1, & \text{jika } x = b \\ \dfrac{x - a}{b - a}, & \text{jika } a < x < b \\ \dfrac{c - x}{c - b}, & \text{jika } b < x < c \end{cases}$$

### 6.4. `TrapezoidalMF` (Trapesium — Tersedia di Library, Tidak Dipakai pada `simulationDraft`)
*Lokasi kode:* `membership_function.dart` baris 79–108 (`left < flatStart <= flatEnd < right`). Notasi: $a = \text{left}, b = \text{flatStart}, c = \text{flatEnd}, d = \text{right}$.

$$\mu(x) = \begin{cases} 0, & \text{jika } x \le a \text{ atau } x \ge d \\ 1, & \text{jika } b \le x \le c \\ \dfrac{x - a}{b - a}, & \text{jika } a < x < b \\ \dfrac{d - x}{d - c}, & \text{jika } c < x < d \end{cases}$$

---

## 7. Variabel Output dan Fungsi Keanggotaannya

- **Nama Variabel Output:** Skor Prioritas Pendampingan (`finalScore` / $Z^*$, dipetakan ke `priorityCategory`).
- **Domain Output:** `[0.0, 100.0]` (`minPriorityScore = 0.0`, `maxPriorityScore = 100.0`).
- **Himpunan Fuzzy Konsekuen (`OutputConsequent`):** Sistem hanya menggunakan **2 himpunan monoton** (tidak ada himpunan konsekuen tengah `Prioritas Sedang`), yang dipartisi saling lepas menjadi `[0.0, 50.0]` dan `[50.0, 100.0]` (`tsukamoto_config.dart` baris 97–104):
  1. **`OutputConsequent.lowPriority` (`Prioritas Rendah`):** `MonotonicDecreasingMF(minDomain: 0.0, maxDomain: 50.0)`.
     - Fungsi keanggotaan langsung: $\mu_{\text{Rendah}}(z) = \dfrac{50 - z}{50 - 0}$ untuk $0 \le z \le 50$ (monoton turun: $\mu=1$ pada $z=0$, $\mu=0$ pada $z=50$).
     - Alasan monoton: Fungsi bersifat monoton turun ketat pada `[0, 50]` sehingga untuk setiap $\alpha \in [0, 1]$ terdapat tepat satu solusi unik $z_i = \mu^{-1}(\alpha)$.
  2. **`OutputConsequent.highPriority` (`Prioritas Tinggi`):** `MonotonicIncreasingMF(minDomain: 50.0, maxDomain: 100.0)`.
     - Fungsi keanggotaan langsung: $\mu_{\text{Tinggi}}(z) = \dfrac{z - 50}{100 - 50}$ untuk $50 \le z \le 100$ (monoton naik: $\mu=0$ pada $z=50$, $\mu=1$ pada $z=100$).
     - Alasan monoton: Fungsi bersifat monoton naik ketat pada `[50, 100]` sehingga setiap $\alpha \in [0, 1]$ memiliki invers unik $z_i$.

- **Pemetaan Kategori Output Akhir (`OutputThresholds`):**  
  `fuzzy_models.dart` baris 116–130 & `tsukamoto_config.dart` baris 105–108 (`lowMaxInclusive = 35.0`, `mediumMaxInclusive = 65.0`):
  - **Rendah (`PriorityCategory.low`):** $Z^* \le 35.0$
  - **Sedang (`PriorityCategory.medium`):** $35.0 < Z^* \le 65.0$
  - **Tinggi (`PriorityCategory.high`):** $Z^* > 65.0$

- **Sub-Rentang Panduan Tindakan (`MentoringGuidanceHelper._classifySubBand`):**  
  *Catatan: Lapisan interpretasi teks saja, tidak mengubah $Z^*$ maupun `PriorityCategory`.*
  - `0–15` ($Z^* \le 15.0$): Sangat Stabil (*Pemantauan Rutin & Pengayaan*)
  - `15–35` ($15.0 < Z^* \le 35.0$): Stabil dengan Catatan Ringan (*Check-in Preventif*)
  - `35–50` ($35.0 < Z^* \le 50.0$): Transisi Awal (*Bimbingan Terarah*)
  - `50–65` ($50.0 < Z^* \le 65.0$): Perlu Perhatian Aktif (*Rencana Belajar Terukur*)
  - `65–82` ($65.0 < Z^* \le 82.0$): Prioritas Segera (*Konsultasi Proaktif PA*)
  - `82–100` ($Z^* > 82.0$): Prioritas Intensif (*Pendampingan Intensif Berkala*)

---

## 8. Rumus $\alpha$-Predikat

*Lokasi kode:* `tsukamoto_engine.dart` baris 36–41 (`advisight`) & baris 32–37 (`akademikft`).

Seluruh aturan menggunakan penghubung **AND** dengan operator **MIN** (irisan Zadeh / T-norm minimum). Untuk aturan ke-$i$ ($i \in \{1, 2, \dots, 27\}$):

$$\alpha_i = \min\Big(\mu_{\text{IPK}, L_{\text{IPK}}(i)}(\text{gpa}),\; \mu_{\text{Kehadiran}, L_{\text{Att}}(i)}(\text{attendance}),\; \mu_{\text{SE}, L_{\text{SE}}(i)}(\text{selfEfficacy})\Big)$$

Aturan dianggap **aktif** apabila $\alpha_i > 0.0$ (`RuleEvaluation.isActive`).

---

## 9. Rumus Nilai $z_i$

*Lokasi kode:* `membership_function.dart` baris 128–162 & `tsukamoto_engine.dart` baris 42 (`advisight`) / baris 38 (`akademikft`).

Setiap nilai $\alpha_i$ di-clamp ke $[0.0, 1.0]$ (`final a = alpha.clamp(0.0, 1.0)`), kemudian diinversikan sesuai konsekuen aturan ke-$i$:

- **Jika konsekuen aturan ke-$i$ adalah `Prioritas Rendah` (`MonotonicDecreasingMF(0, 50)`):**
  $$z_i = z_{\max} - \alpha_i (z_{\max} - z_{\min}) = 50.0 - 50.0 \cdot \alpha_i$$
  Saat $\alpha_i = 1.0 \implies z_i = 0.0$; saat $\alpha_i = 0.0 \implies z_i = 50.0$.

- **Jika konsekuen aturan ke-$i$ adalah `Prioritas Tinggi` (`MonotonicIncreasingMF(50, 100)`):**
  $$z_i = z_{\min} + \alpha_i (z_{\max} - z_{\min}) = 50.0 + 50.0 \cdot \alpha_i$$
  Saat $\alpha_i = 0.0 \implies z_i = 50.0$; saat $\alpha_i = 1.0 \implies z_i = 100.0$.

*Catatan implementasi:* Di dalam loop `for (final rule in cfg.rules)`, nilai `crispZ` dihitung untuk seluruh 27 aturan (bahkan ketika $\alpha_i = 0$, di mana `crispZ = 50.0`), tetapi `sumAlpha` dan `sumAlphaZ` **hanya mengakumulasi** aturan dengan `alpha > 0.0` (dan secara aljabar $0.0 \times 50.0 = 0.0$ juga tidak memengaruhi pembilang).

---

## 10. Rumus Defuzzifikasi

*Lokasi kode:* `tsukamoto_defuzzifier.dart` baris 25–50 (`advisight`) & `tsukamoto_engine.dart` baris 60–78 (`akademikft`).

Metode yang digunakan adalah **rata-rata terbobot (*weighted average*)**:

$$Z^* = \frac{\sum_{i=1}^{27} \alpha_i \cdot z_i}{\sum_{i=1}^{27} \alpha_i}$$

- $\alpha_i$: $\alpha$-predikat (kekuatan aktivasi) aturan ke-$i$.
- $z_i$: nilai output crisp hasil invers fungsi keanggotaan monoton aturan ke-$i$.
- $\sum_{i=1}^{27} \alpha_i \cdot z_i$: total kontribusi terbobot (`sumAlphaZ`).
- $\sum_{i=1}^{27} \alpha_i$: total bobot aktivasi seluruh aturan aktif (`sumAlpha`).

**Penanganan penyebut nol (`sumAlpha <= 0`):**  
Jika `sumAlpha <= 0.0 || sumAlpha.isNaN || sumAlpha.isInfinite`, sistem **tidak membagi dengan nol** dan tidak menghasilkan `NaN`/`Infinity`/`0.0`. Sistem mengembalikan `TsukamotoStatus.noActiveRules` dengan `sumAlpha = 0.0`, `sumAlphaZ = 0.0`, `finalScore = null`, dan `priorityCategory = null`.

---

## 11. Tabel Lengkap 27 Aturan

**Urutan iterasi pada kode (`IMPLEMENTED FACT`):**  
`TsukamotoRuleBase.buildDefault27Rules()` & `TsukamotoConfig._buildSimulationRules()` membentuk seluruh $3 \times 3 \times 3 = 27$ kombinasi unik dengan loop bersarang: **outer = IPK**, **middle = Kehadiran**, **inner = Self-Efficacy** (urutan `FuzzyLevel.values`: `Rendah`, `Sedang`, `Tinggi`).

**Rumus pembangkitan konsekuen (`IMPLEMENTED FACT`):**
$$\text{RiskScore} = P(\text{IPK}) + P(\text{Kehadiran}) + P(\text{SE}), \quad P(\text{Rendah})=2,\; P(\text{Sedang})=1,\; P(\text{Tinggi})=0$$
$$\text{Konsekuen} = \begin{cases} \text{Prioritas Tinggi (`highPriority`)}, & \text{jika } \text{RiskScore} \ge 3 \\ \text{Prioritas Rendah (`lowPriority`)}, & \text{jika } \text{RiskScore} < 3 \end{cases}$$

Terdapat **16 aturan** berkonsekuen `Prioritas Tinggi` dan **11 aturan** berkonsekuen `Prioritas Rendah`.

| No. | Absensi | IPK | Self-Efficacy | Konsekuen | Dasar aturan (Kode Aktual) |
|---:|---|---|---|---|---|
| 1 | Rendah | Rendah | Rendah | Prioritas Tinggi | `Skor risiko komposit = 6/6` ($\ge 3$) |
| 2 | Rendah | Rendah | Sedang | Prioritas Tinggi | `Skor risiko komposit = 5/6` ($\ge 3$) |
| 3 | Rendah | Rendah | Tinggi | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 4 | Sedang | Rendah | Rendah | Prioritas Tinggi | `Skor risiko komposit = 5/6` ($\ge 3$) |
| 5 | Sedang | Rendah | Sedang | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 6 | Sedang | Rendah | Tinggi | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 7 | Tinggi | Rendah | Rendah | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 8 | Tinggi | Rendah | Sedang | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 9 | Tinggi | Rendah | Tinggi | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 10 | Rendah | Sedang | Rendah | Prioritas Tinggi | `Skor risiko komposit = 5/6` ($\ge 3$) |
| 11 | Rendah | Sedang | Sedang | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 12 | Rendah | Sedang | Tinggi | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 13 | Sedang | Sedang | Rendah | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 14 | Sedang | Sedang | Sedang | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 15 | Sedang | Sedang | Tinggi | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 16 | Tinggi | Sedang | Rendah | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 17 | Tinggi | Sedang | Sedang | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 18 | Tinggi | Sedang | Tinggi | Prioritas Rendah | `Skor risiko komposit = 1/6` ($< 3$) |
| 19 | Rendah | Tinggi | Rendah | Prioritas Tinggi | `Skor risiko komposit = 4/6` ($\ge 3$) |
| 20 | Rendah | Tinggi | Sedang | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 21 | Rendah | Tinggi | Tinggi | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 22 | Sedang | Tinggi | Rendah | Prioritas Tinggi | `Skor risiko komposit = 3/6` ($\ge 3$) |
| 23 | Sedang | Tinggi | Sedang | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 24 | Sedang | Tinggi | Tinggi | Prioritas Rendah | `Skor risiko komposit = 1/6` ($< 3$) |
| 25 | Tinggi | Tinggi | Rendah | Prioritas Rendah | `Skor risiko komposit = 2/6` ($< 3$) |
| 26 | Tinggi | Tinggi | Sedang | Prioritas Rendah | `Skor risiko komposit = 1/6` ($< 3$) |
| 27 | Tinggi | Tinggi | Tinggi | Prioritas Rendah | `Skor risiko komposit = 0/6` ($< 3$) |

**Verifikasi Cakupan & Aktivasi Nol pada `simulationDraft` (`IMPLEMENTED FACT`):**
1. Seluruh 27 kombinasi input ada dan unik (terverifikasi pada `tsukamoto_engine_test.dart`).
2. Untuk satu titik input spesifik, antara **1 sampai 8 aturan** aktif ($\alpha_i > 0$), sedangkan 19–26 aturan sisanya bernilai $\alpha_i = 0$ (tidak berkontribusi).
3. Apakah seluruh aturan bisa tidak aktif ($\sum \alpha_i = 0$) pada `TsukamotoConfig.simulationDraft`? **Secara matematis tidak mungkin** untuk input valid dalam domain. Verifikasi numerik pada grid penuh membuktikan:
   - $\min \sum \mu_{\text{IPK}}(x) = 0.5333$ (pada $x=2.35$); $\min \max \mu_{\text{IPK}}(x) = 0.2963$
   - $\min \sum \mu_{\text{Kehadiran}}(x) = 0.5000$ (pada $x=65.0$); $\min \max \mu_{\text{Kehadiran}}(x) = 0.3077$
   - $\min \sum \mu_{\text{SE}}(x) = 0.4000$ (pada $x=2.20$); $\min \max \mu_{\text{SE}}(x) = 0.2308$
   Oleh karena itu, setiap titik valid dalam domain selalu memiliki minimal satu kombinasi aturan dengan $\alpha_i \ge 0.2308 > 0$. Kondisi `noActiveRules` hanya dapat terjadi apabila pengguna menyuntikkan `overrideConfig` kustom yang memiliki celah (*gap*) antar kurva (seperti diuji pada unit test `gapConfig`).

---

## 12. Inventaris Seluruh Nilai Numerik

Daftar lengkap inventaris parameter numerik disajikan ringkas di bawah ini dan dijabarkan menyeluruh dalam workbook [FUZZY_PARAMETER_REFERENCE_MATRIX.xlsx](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/FUZZY_PARAMETER_REFERENCE_MATRIX.xlsx) (Sheet `Parameter_Inventory`).

| No. | Parameter | Nilai Aktual | Lokasi Kode (Advisight / AkademikFT) | Bukti Dokumentasi | Referensi Ilmiah | Status |
|---:|---|---:|---|---|---|---|
| 1 | `minGpa` | `0.00` | `app_constants.dart:14` / `app_constants.dart:13`, DB `CHECK` | Konstanta domain + schema DB | Permendikbudristek 53/2023 (skala 0–4) | `LITERATURE SUPPORTED` |
| 2 | `maxGpa` | `4.00` | `app_constants.dart:15` / `app_constants.dart:14`, DB `CHECK` | Konstanta domain + schema DB | Permendikbudristek 53/2023 (skala 0–4) | `LITERATURE SUPPORTED` |
| 3 | `minAttendanceScore` | `0.0` | `app_constants.dart:16` / `app_constants.dart:15`, DB `CHECK` | Konstanta persentase + schema DB | Standar persentase 0–100% | `LITERATURE SUPPORTED` |
| 4 | `maxAttendanceScore` | `100.0` | `app_constants.dart:17` / `app_constants.dart:16`, DB `CHECK` | Konstanta persentase + schema DB | Standar persentase 0–100% | `LITERATURE SUPPORTED` |
| 5 | `requiredCompletedSemesters` | `4` | `validate_academic_readiness_usecase.dart:36` / `academic_data_repository.dart:374`, `views.sql:20` | Ketentuan riset 4 semester AkademikQ | Tidak ada (desain studi internal) | `EMPIRICAL JUSTIFICATION REQUIRED` |
| 6 | `minSelfEfficacy` | `1.00` | `app_constants.dart:18` / `app_constants.dart:17`, `data.sql:212` | `answer_options` skala Likert 1–4 | Darmayanti et al. (2024) [TIASS], Azwar (2012) | `LITERATURE SUPPORTED` |
| 7 | `maxSelfEfficacy` | `4.00` | `app_constants.dart:19` / `app_constants.dart:18`, `data.sql:215` | `answer_options` skala Likert 1–4 | Darmayanti et al. (2024) [TIASS], Azwar (2012) | `LITERATURE SUPPORTED` |
| 8 | Total butir aktif TIASS | `16` | `data.sql:191` (`questions` aktif=16, 4 dimensi) | Seed `public.questions` | Darmayanti et al. (2024) [adaptasi] | `DOCUMENTED JUSTIFICATION` |
| 9 | Lebar overlap kurva input | `10%` skala (`0.40`, `10.0`, `0.30`) | `tsukamoto_config.dart:72–75` / `:77–80` | Komentar kode *"Overlap 10% dari rentang skala"* | Tidak ada rujukan literatur untuk 10% | `EMPIRICAL JUSTIFICATION REQUIRED` |
| 10 | IPK Rendah `flatEnd` | `2.00` | `tsukamoto_config.dart:79` / `:84` | Juga muncul di `KK1178_P8_fuzzy.pdf` slide 42 | Belum ada rujukan jurnal spesifik | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 11 | IPK Rendah `zeroStart` | `2.75` | `tsukamoto_config.dart:79` / `:84` | Slide 42 & selaras `FactThresholdConfig` | Batas bawah predikat Sangat Memuaskan (`>2.75` / `2.76`) Permendikbudristek 53/2023 | `LITERATURE SUPPORTED` (konsep batas regulasi; kurva linear belum tervalidasi) |
| 12 | IPK Sedang `left` | `2.35` | `tsukamoto_config.dart:80` / `:85` | Diubah dari `2.25` (slide 42 & test unit) demi overlap `0.40` | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 13 | IPK Sedang `peak` | `2.95` | `tsukamoto_config.dart:80` / `:85` | Berbeda dari `3.00` (unit test) / `~2.85` (slide 42) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 14 | IPK Sedang `right` | `3.50` | `tsukamoto_config.dart:80` / `:85` | Slide 42 & `FactThresholdConfig` | Batas atas Sangat Memuaskan / awal Pujian (`>3.50`) Permendikbudristek 53/2023 | `LITERATURE SUPPORTED` (konsep batas regulasi; kurva segitiga belum tervalidasi) |
| 15 | IPK Tinggi `zeroEnd` | `3.10` | `tsukamoto_config.dart:81` / `:86` | Ditentukan agar `3.50 - 3.10 = 0.40` (berbeda dari `2.85` di slide 42) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 16 | IPK Tinggi `flatStart` | `3.60` | `tsukamoto_config.dart:81` / `:86` | Juga muncul di `KK1178_P8_fuzzy.pdf` slide 42 | Tidak ada (di regulasi Pujian `> 3.50`) | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 17 | Kehadiran Rendah `flatEnd` | `55.0` | `tsukamoto_config.dart:86` / `:91` | Tidak ada catatan asal nilai | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 18 | Kehadiran Rendah `zeroStart` | `75.0` | `tsukamoto_config.dart:86` / `:91` | `MentoringGuidanceHelper:321` & `FactThresholdConfig:23` (syarat UAS) | Regulasi syarat minimum kehadiran UAS 75% PT Indonesia | `LITERATURE SUPPORTED` (batas regulasi crisp; fungsi linear belum tervalidasi) |
| 19 | Kehadiran Sedang `left` | `65.0` | `tsukamoto_config.dart:87` / `:92` | `75.0 - 10.0 = 65.0` (aturan overlap 10%) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 20 | Kehadiran Sedang `peak` | `77.5` | `tsukamoto_config.dart:87` / `:92` | Titik tengah `(65.0 + 90.0)/2 = 77.5` | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 21 | Kehadiran Sedang `right` | `90.0` | `tsukamoto_config.dart:87` / `:92` | Batas kanan `Sedang` | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 22 | Kehadiran Tinggi `zeroEnd` | `80.0` | `tsukamoto_config.dart:88` / `:93` | `90.0 - 10.0 = 80.0` | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 23 | Kehadiran Tinggi `flatStart` | `95.0` | `tsukamoto_config.dart:88` / `:93` | Tidak ada catatan asal nilai | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 24 | Self-Efficacy Rendah `flatEnd` | `1.75` | `tsukamoto_config.dart:93` / `:98` | Tidak ada catatan asal nilai (lebih rendah dari hipotetik Azwar `2.00`) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 25 | Self-Efficacy Rendah `zeroStart` | `2.50` | `tsukamoto_config.dart:93` / `:98` | Titik tengah matematis Likert `(1+4)/2 = 2.50` (`FactThresholdConfig:26`) | Azwar (2012) menyebut `2.50` sebagai Mean hipotetik ($M$), bukan batas atas `Rendah` | `EMPIRICAL JUSTIFICATION REQUIRED` |
| 26 | Self-Efficacy Sedang `left` | `2.20` | `tsukamoto_config.dart:94` / `:99` | `2.50 - 0.30 = 2.20` (aturan overlap 10%) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 27 | Self-Efficacy Sedang `peak` | `2.75` | `tsukamoto_config.dart:94` / `:99` | Tidak ada catatan (bergeser +0.25 dari mean hipotetik `2.50`) | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 28 | Self-Efficacy Sedang `right` | `3.25` | `tsukamoto_config.dart:94` / `:99` | Juga dipakai di `FactThresholdConfig:29` sebagai "kuartil atas" skala 1–4 | Tidak ada rujukan psikometri TIASS | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 29 | Self-Efficacy Tinggi `zeroEnd` | `2.95` | `tsukamoto_config.dart:95` / `:100` | `3.25 - 0.30 = 2.95` | Tidak ada (dekat norma tinggi hipotetik Azwar `3.00`, tetapi belum didokumentasi) | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 30 | Self-Efficacy Tinggi `flatStart` | `3.40` | `tsukamoto_config.dart:95` / `:100` | Tidak ada catatan asal nilai | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 31 | Konsekuen Rendah domain | `[0.0, 50.0]` | `tsukamoto_config.dart:97–100` / `:104–107` | Komentar kode: partisi bersih agar `Prioritas Rendah` tidak menghasilkan `> 50` | Tidak ada rujukan jurnal untuk partisi `0–50 / 50–100` | `EMPIRICAL JUSTIFICATION REQUIRED` |
| 32 | Konsekuen Tinggi domain | `[50.0, 100.0]` | `tsukamoto_config.dart:101–104` / `:108–111` | Partisi atas domain `0–100` | Tidak ada | `EMPIRICAL JUSTIFICATION REQUIRED` |
| 33 | `OutputThresholds.lowMaxInclusive` | `35.0` | `tsukamoto_config.dart:106` / `:114` | `TODO(research-thresholds)` di AkademikFT | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 34 | `OutputThresholds.mediumMaxInclusive` | `65.0` | `tsukamoto_config.dart:107` / `:115` | `TODO(research-thresholds)` di AkademikFT | Tidak ada | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 35 | Poin Risiko Aturan (`2 / 1 / 0`) & Cut-off `>= 3` | `2, 1, 0`, `>= 3` | `tsukamoto_rule_base.dart:19–45` / `tsukamoto_config.dart:120–159` | Docstring: `Preliminary simulation mapping... TODO(research-rules)` | Tidak ada (bobotsimetris 1:1:1 tanpa validasi pakar) | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 36 | Sub-rentang Panduan PA (`15, 35, 50, 65, 82`) | `15.0, 35.0, 50.0, 65.0, 82.0` | `mentoring_guidance_helper.dart:87–132` / `:107–152` | Tidak ada dasar angka | Konsep bertingkat MTSS/NACADA tanpa angka spesifik | `UNVERIFIED` (**BELUM MEMILIKI DASAR ILMIAH YANG TERVERIFIKASI**) |
| 37 | Sub-ambang saran PA (`2.50, 75.0, 85.0, 80%, 3.0`) | `2.50, 75.0, 85.0, 3.0` | `mentoring_guidance_helper.dart:309–345` / `:328–364` | `75%` menyebut syarat ujian; angka lainnya heuristik UI | `75%` didukung syarat UAS; angka lain belum terverifikasi | `UNVERIFIED` (kecuali `75%`) |

---

## 13. Penelusuran Asal dan Justifikasi Angka

Menjawab enam pertanyaan utama Bagian 8 untuk setiap kelompok parameter:

1. **Apakah angka berasal dari penelitian terdahulu?**
   - **Domain skala `1–4` & 4 dimensi TIASS:** Ya, berasal dari instrumen TIASS (Darmayanti et al., 2024).
   - **Seluruh parameter kurva (`2.00`, `2.35`, `2.95`, `3.10`, `3.60`, `55`, `65`, `77.5`, `80`, `90`, `95`, `1.75`, `2.20`, `2.75`, `2.95`, `3.25`, `3.40`), ambang `35/65`, bobot risiko aturan `2/1/0 (>=3)`, dan sub-rentang `15/35/50/65/82`:** **Tidak.** Tidak ada satu pun sitasi ilmiah pada source code yang menetapkan angka-angka kurva tersebut.
2. **Apakah angka berdasarkan standar resmi?**
   - **Domain IPK `0.00–4.00` serta titik transisi `2.75` dan `3.50`:** Berkaitan langsung dengan standar predikat kelulusan nasional (Permendikbudristek No. 53 Tahun 2023).
   - **Domain kehadiran `0–100%` dan titik `75.0%`:** Berkaitan langsung dengan standar umum syarat minimum kehadiran UAS `75%` di perguruan tinggi Indonesia.
   - **Nilai selain itu:** Bukan standar resmi pemerintah atau institusi.
3. **Apakah angka merupakan hasil keputusan peneliti/pengembang?**
   - **Ya.** Komentar kode menunjukkan keputusan rancangan internal berupa aturan *overlap 10%* dan pembagian konsekuen simetris `0–50 / 50–100`, serta perbandingan dengan bahan ajar `KK1178_P8_fuzzy.pdf` (slide 42) memperlihatkan bahwa bentuk dasar grafik IPK awalnya mengadopsi contoh latihan perkuliahan (`2.00, 2.75, 2.25, 3.50, 2.85, 3.60`) lalu dimodifikasi menjadi `(2.00, 2.75, 2.35, 2.95, 3.50, 3.10, 3.60)` agar lebar overlap tepat `0.40` (10%).
4. **Apakah angka diperoleh dari distribusi data penelitian?**
   - **Tidak.** Data 50 responden pada AkademikQ belum pernah digunakan untuk menghitung kuantil empiris, *clustering* (Fuzzy C-Means), maupun kalibrasi kurva pada `TsukamotoConfig`.
5. **Apakah angka hanya dipilih sebagai asumsi awal saat implementasi?**
   - **Ya.** Docstring `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` (baris 31–35, 68–71, 112, 122–125) secara jujur mengonfirmasi bahwa seluruh angka tersebut adalah **nilai simulasi awal (`PRELIMINARY SIMULATION VALUES ONLY`)** yang dibuat sambil menunggu tinjauan literatur dan validasi pakar.
6. **Apakah ada bukti yang cukup untuk mempertahankannya dalam penelitian akademik?**
   - **Belum cukup** untuk parameter kurva, 27 aturan, dan threshold output `35/65`. Jika tetap dipakai dalam skripsi/publikasi tanpa perubahan, peneliti wajib melakukan **validasi pakar (*expert judgment*)** dan/atau **analisis empiris/sensitivitas** untuk membuktikan kesesuaiannya, serta memperbaiki anomali aturan #14 yang teridentifikasi di Bagian 15–16.

---

## 14. Daftar Jurnal dan Referensi Ilmiah

Ringkasan referensi terverifikasi (selengkapnya beserta uraian dukungan dan keterbatasan tersedia pada [FUZZY_LITERATURE_REVIEW.md](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/advisight/FUZZY_LITERATURE_REVIEW.md)):

1. **Darmayanti, K. K. H., et al. (2024).** *Testing psychometric property on the Indonesian Academic Self-Efficacy Scale (TIASS)*. Jurnal Psikologi, 23(2), 154–175. DOI: https://doi.org/10.14710/jp.23.2.154-175
2. **Credé, M., Roch, S. G., & Kieszczynka, U. M. (2010).** *Class attendance in college: A meta-analytic review of the relationship of class attendance with grades and student characteristics*. Review of Educational Research, 80(2), 272–295. DOI: https://doi.org/10.3102/0034654310362998
3. **Richardson, M., Abraham, C., & Bond, R. (2012).** *Psychological correlates of university students' academic performance: A systematic review and meta-analysis*. Psychological Bulletin, 138(2), 353–387. DOI: https://doi.org/10.1037/a0026838
4. **Zajacova, A., Lynch, S. M., & Espenshade, T. J. (2005).** *Self-efficacy, stress, and academic success in college*. Research in Higher Education, 46(6), 677–706. DOI: https://doi.org/10.1007/s11162-004-4139-z
5. **Bandura, A. (1997).** *Self-Efficacy: The Exercise of Control*. New York: W. H. Freeman and Company. ISBN: 978-0716726265.
6. **Azwar, S. (2012).** *Penyusunan Skala Psikologi* (Ed. 2). Yogyakarta: Pustaka Pelajar.
7. **Kemendikbudristek RI (2023).** *Permendikbudristek Nomor 53 Tahun 2023 tentang Penjaminan Mutu Pendidikan Tinggi* (Predikat Kelulusan IPK). JDIH BPK RI.
8. **Zadeh, L. A. (1965).** *Fuzzy sets*. Information and Control, 8(3), 338–353. DOI: https://doi.org/10.1016/S0019-9958(65)90241-X
9. **Tsukamoto, Y. (1979).** *An approach to fuzzy reasoning method*. Dalam M. M. Gupta, R. K. Ragade, & R. R. Yager (Eds.), Advances in Fuzzy Set Theory and Applications (hlm. 137–149). Amsterdam: North-Holland.
10. **Kusumadewi, S., & Purnomo, H. (2010).** *Aplikasi Logika Fuzzy untuk Pendukung Keputusan* (Ed. 2). Yogyakarta: Graha Ilmu. ISBN: 978-979-756-632-6.
11. **Klir, G. J., & Yuan, B. (1995).** *Fuzzy Sets and Fuzzy Logic: Theory and Applications*. Prentice Hall PTR. ISBN: 978-0131011717.
12. **Ross, T. J. (2010).** *Fuzzy Logic with Engineering Applications* (3rd ed.). John Wiley & Sons. ISBN: 978-0470743768.
13. **Aryanto, F. H. D., et al. (2025).** *Deteksi tingkat stres mahasiswa dengan logika fuzzy Tsukamoto*. RIGGS, 4(2), 3462–3471. DOI: https://doi.org/10.31004/riggs.v4i2.1042
14. **Sutisna, M. G., et al. (2025).** *Sistem pendukung keputusan tingkat stres mahasiswa dengan fuzzy Mamdani*. RIGGS, 4(1), 255–264. DOI: https://doi.org/10.31004/riggs.v4i1.403
15. **Alhafiz, M. R., & Sriani. (2026).** *Penerapan logika fuzzy Tsukamoto sebagai sistem pendukung keputusan penentuan mata kuliah pilihan mahasiswa ilmu komputer XYZ*. JURIKOM, 13(1). DOI: https://doi.org/10.30865/jurikom.v13i1.9453
16. **Tinto, V. (1993).** *Leaving College: Rethinking the Causes and Cures of Student Attrition* (2nd ed.). University of Chicago Press.

---

## 15. Analisis Kelayakan Setiap Parameter

Klasifikasi: **A** = Didukung kuat; **B** = Didukung sebagian; **C** = Perlu justifikasi empiris; **D** = Tidak memiliki dasar memadai.

| Parameter Aktual | Bukti yang Tersedia | Kesesuaian dengan Penelitian | Kekurangan | Rekomendasi | Klasifikasi |
|---|---|---|---|---|---|
| Pemilihan 3 Variabel (`IPK`, `Kehadiran`, `Self-Efficacy`) | Credé et al. (2010), Richardson et al. (2012), TIASS Darmayanti et al. (2024) | Sangat tinggi; mencakup dimensi kognitif, perilaku, & psikologis | Belum dibuktikan bobot relatif ketiganya pada sampel lokal | Pertahankan ketiga variabel; uji korelasi/regresi lokal | **A** |
| Domain Input (`0–4`, `0–100%`, `1–4`) | Permendikbudristek 53/2023, `answer_options` TIASS, DB `CHECK` | Sangat tinggi dan identik dengan data mentah | Syarat `completed_semesters == 4` spesifik studi | Pertahankan domain; jelaskan syarat 4 semester di metodologi | **A** |
| Batas transisi IPK `2.75` & `3.50`, Kehadiran `75.0%` | Permendikbudristek 53/2023 & aturan UAS 75% | Selaras regulasi nasional & operasional kampus | Regulasi bersifat *crisp*, belum memvalidasi lebar lereng fuzzy | Pertahankan sebagai anchor titik kritis saat kalibrasi pakar | **B** |
| Titik tengah Self-Efficacy `2.50` (`zeroStart`) | Titik tengah matematis Likert 1–4 & Azwar (2012) | Konsep skala jelas | Norma 3 kategori hipotetik Azwar ($M \pm 1SD$) justru menghasilkan `2.00` dan `3.00`, bukan `2.50`–`3.25` | Evaluasi ulang menggunakan distribusi skor empiris TIASS & norma Azwar | **B** |
| Parameter kurva IPK lainnya (`2.00, 2.35, 2.95, 3.10, 3.60`) & aturan overlap `10%` | Komentar kode + modifikasi dari `KK1178_P8_fuzzy.pdf` | Menghasilkan cakupan penuh ($\sum \alpha > 0$) | Titik silang $\mu \approx 0.30\text{–}0.38$ (bukan partisi `0.5`); tidak ada justifikasi angka | Lakukan validasi Dosen PA / distribusi IPK aktual & analisis sensitivitas | **C** |
| Parameter kurva Kehadiran (`55, 65, 77.5, 80, 90, 95`) | Tidak ada rujukan ilmiah selain `overlap 10%` | Secara intuitif membedakan kehadiran buruk–sangat baik | Tidak ada bukti bahwa `< 55%` vs `65–90%` mencerminkan data aktual atau SOP prodi | Kalibrasi memakai data kehadiran aktual mahasiswa & wawancara PA | **C** |
| Parameter kurva Self-Efficacy (`1.75, 2.20, 2.75, 2.95, 3.25, 3.40`) | Tidak ada rujukan norma TIASS | Domain benar (`1–4`), tetapi letak kurva bergeser ke kanan tanpa alasan terdokumentasi | Rentan salah klasifikasi bila distribusi TIASS mahasiswa berbeda | Uji kuantil empiris / norma Azwar pada skor TIASS responden | **C** |
| Desain **2 Konsekuen Monoton** `[0,50]`, `[50,100]` & **27 Aturan** (`riskPoints 2/1/0 >= 3`) | Docstring `simulationDraft` (simulasi awal) | Semua 27 kombinasi lengkap | **Anomali kritis:** tidak ada konsekuen `Sedang`, sehingga kasus `Sedang–Sedang–Sedang` (`R14`) mendapat `Z*=100.0` (sama dengan kondisi terburuk), dan penurunan kehadiran dari `77.5%` ke `65%` justru menurunkan skor `100` $\to$ `75` | Tinjau ulang desain konsekuen (mis. 3 tingkat / fungsi monoton bertingkat atau penyesuaian rule base bersama pakar PA) sebelum riset lanjutan | **D** |
| Ambang Output `35.0` & `65.0` serta Sub-band `15/35/50/65/82` | `TODO(research-thresholds)` di AkademikFT; narasi terinspirasi MTSS | Praktis untuk UI | Tidak ada dasar teoretis/empiris; belum terkalibrasi terhadap keputusan nyata PA | Kalibrasi cut-off menggunakan *ROC/expert labeling* oleh Dosen PA | **D** |

### Alternatif Metodologis untuk Penyempurnaan Parameter
1. **Validasi Pakar (*Expert Judgment* / Metode Delphi):** Melibatkan beberapa Dosen PA berpengalaman untuk menilai batas linguistik `Rendah/Sedang/Tinggi` serta menentukan konsekuen 27 aturan. *Kelebihan:* sesuai konteks pembinaan institusi; *Keterbatasan:* mengandung subjektivitas antarpenilai; *Bukti yang diperlukan:* lembar kuesioner pakar, *Content Validity Ratio* (CVR) / *inter-rater agreement* ($\kappa$).
2. **Penentuan Berbasis Distribusi Data Empiris (Statistik Kuantil / Norma Azwar / Fuzzy C-Means):** Menghitung kuantil/persentil atau $M \pm k \cdot SD$ dari data aktual mahasiswa pada database AkademikQ. *Kelebihan:* objektif dan berakar pada populasi sasaran; *Keterbatasan:* bergantung pada ukuran dan representativitas sampel (`N=50`); *Bukti yang diperlukan:* statistik deskriptif, uji normalitas, dan output klaster.
3. **Adopsi Standar Akademik Resmi sebagai Titik Jangkar (*Anchor Points*):** Mengunci batas IPK pada `2.75` dan `3.50` (Permendikbudristek 53/2023) serta Kehadiran pada `75%` (syarat UAS) dengan partisi fuzzy Ruspini ($\sum \mu = 1$, titik silang $\mu = 0.50$). *Kelebihan:* mudah dipertahankan secara regulasi; *Keterbatasan:* batas regulasi kelulusan belum tentu linear dengan kebutuhan bimbingan dini; *Bukti yang diperlukan:* pedoman akademik institusi.
4. **Analisis Sensitivitas & Validasi Klasifikasi (*Confusion Matrix / Agreement*):** Membandingkan output skor/kategori sistem terhadap penilaian manual Dosen PA pada sampel mahasiswa. *Kelebihan:* menguji ketahanan model dan mengoreksi anomali seperti Rule #14; *Keterbatasan:* membutuhkan *ground truth* penilaian PA; *Bukti yang diperlukan:* matriks kesesuaian, akurasi/F1, dan kurva sensitivitas parameter.

---

## 16. Simulasi Perhitungan Manual

Seluruh 4 simulasi di bawah ini menggunakan input valid dalam domain dan **diverifikasi langsung** terhadap implementasi `TsukamotoEngine` (`advisight` & `akademikft`). *(Catatan: batas kategori output `35.0` dan `65.0` masih merupakan nilai simulasi yang memerlukan validasi.)*

### Simulasi 1 — Mahasiswa Kondisi Akademik Baik
- **Input Awal:** `IPK = 3.75`, `Kehadiran = 92.5%`, `Self-Efficacy = 3.50`
- **Fuzzifikasi:**
  - IPK (`3.75`): $\mu_{\text{Rendah}} = 0$ ($3.75 \ge 2.75$), $\mu_{\text{Sedang}} = 0$ ($3.75 \ge 3.50$), $\mu_{\text{Tinggi}} = 1.0000$ ($3.75 \ge 3.60$)
  - Kehadiran (`92.5%`): $\mu_{\text{Rendah}} = 0$ ($92.5 \ge 75$), $\mu_{\text{Sedang}} = 0$ ($92.5 \ge 90$), $\mu_{\text{Tinggi}} = \dfrac{92.5 - 80.0}{95.0 - 80.0} = \dfrac{12.5}{15.0} = 0.8333$
  - Self-Efficacy (`3.50`): $\mu_{\text{Rendah}} = 0$ ($3.50 \ge 2.50$), $\mu_{\text{Sedang}} = 0$ ($3.50 \ge 3.25$), $\mu_{\text{Tinggi}} = 1.0000$ ($3.50 \ge 3.40$)
- **Aturan Aktif & Inversi:**
  - Hanya **Rule #27** (`IPK Tinggi AND Kehadiran Tinggi AND SE Tinggi -> Prioritas Rendah [0..50]`):
    - $\alpha_{27} = \min(1.0000,\; 0.8333,\; 1.0000) = 0.8333$
    - $z_{27} = 50.0 - 50.0 \times \left(\dfrac{5}{6}\right) = 50.0 - 41.6667 = 8.3333$
- **Defuzzifikasi:**
  - Pembilang $\sum \alpha_i z_i = 0.8333 \times 8.3333 = 6.9444$
  - Penyebut $\sum \alpha_i = 0.8333$
  - $Z^* = \dfrac{6.9444}{0.8333} = 8.3333$ $\to$ dibulatkan di UI: **`8.33`**
- **Kategori Output:** `Rendah` ($Z^* \le 35.0$; sub-band `0–15 Sangat Stabil`). *(Batas kategori masih perlu validasi).*

### Simulasi 2A — Mahasiswa Kondisi Menengah (Zona Overlap — Menghasilkan Kategori `Sedang`)
*(Identik dengan test vector `threshold_near_35_b` di `akademikft_golden.json` baris 2038–2105)*
- **Input Awal:** `IPK = 3.20`, `Kehadiran = 83.0%`, `Self-Efficacy = 3.05`
- **Fuzzifikasi:**
  - IPK (`3.20`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = \dfrac{3.50 - 3.20}{3.50 - 2.95} = \dfrac{0.30}{0.55} = 0.5455$, $\mu_{\text{Tinggi}} = \dfrac{3.20 - 3.10}{3.60 - 3.10} = \dfrac{0.10}{0.50} = 0.2000$
  - Kehadiran (`83.0%`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = \dfrac{90.0 - 83.0}{90.0 - 77.5} = \dfrac{7.0}{12.5} = 0.5600$, $\mu_{\text{Tinggi}} = \dfrac{83.0 - 80.0}{95.0 - 80.0} = \dfrac{3.0}{15.0} = 0.2000$
  - Self-Efficacy (`3.05`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = \dfrac{3.25 - 3.05}{3.25 - 2.75} = \dfrac{0.20}{0.50} = 0.4000$, $\mu_{\text{Tinggi}} = \dfrac{3.05 - 2.95}{3.40 - 2.95} = \dfrac{0.10}{0.45} = 0.2222$
- **Aturan Aktif (8 aturan):**
  1. **R14** (`Sedang, Sedang, Sedang -> Tinggi`): $\alpha_{14} = \min(0.5455, 0.56, 0.40) = 0.4000$, $z_{14} = 50 + 50(0.40) = 70.0000$, $\alpha z = 28.0000$
  2. **R15** (`Sedang, Sedang, Tinggi -> Rendah`): $\alpha_{15} = \min(0.5455, 0.56, 0.2222) = 0.2222$, $z_{15} = 50 - 50(0.2222) = 38.8889$, $\alpha z = 8.6420$
  3. **R17** (`Sedang, Tinggi, Sedang -> Rendah`): $\alpha_{17} = \min(0.5455, 0.20, 0.40) = 0.2000$, $z_{17} = 50 - 50(0.20) = 40.0000$, $\alpha z = 8.0000$
  4. **R18** (`Sedang, Tinggi, Tinggi -> Rendah`): $\alpha_{18} = 0.2000$, $z_{18} = 40.0000$, $\alpha z = 8.0000$
  5. **R23** (`Tinggi, Sedang, Sedang -> Rendah`): $\alpha_{23} = 0.2000$, $z_{23} = 40.0000$, $\alpha z = 8.0000$
  6. **R24** (`Tinggi, Sedang, Tinggi -> Rendah`): $\alpha_{24} = 0.2000$, $z_{24} = 40.0000$, $\alpha z = 8.0000$
  7. **R26** (`Tinggi, Tinggi, Sedang -> Rendah`): $\alpha_{26} = 0.2000$, $z_{26} = 40.0000$, $\alpha z = 8.0000$
  8. **R27** (`Tinggi, Tinggi, Tinggi -> Rendah`): $\alpha_{27} = 0.2000$, $z_{27} = 40.0000$, $\alpha z = 8.0000$
- **Defuzzifikasi:**
  - Pembilang $\sum \alpha_i z_i = 28.0000 + 8.641975 + 6(8.0000) = 84.641975$
  - Penyebut $\sum \alpha_i = 0.4000 + 0.222222 + 6(0.2000) = 1.822222$
  - $Z^* = \dfrac{84.641975}{1.822222} = 46.449864$ $\to$ tampilan UI: **`46.45`**
- **Kategori Output:** `Sedang` ($35.0 < Z^* \le 65.0$; sub-band `35–50 Transisi Awal`). *(Batas kategori masih perlu validasi).*

### Simulasi 2B — Mahasiswa Kondisi Menengah Murni pada Titik Puncak `Sedang` (Demonstrasi Anomali R14)
*(Identik dengan test case di `evaluate_fuzzy_tsukamoto_usecase_test.dart` baris 76–83 dan `pure_med_med_med` di `akademikft_golden.json`)*
- **Input Awal:** `IPK = 2.95`, `Kehadiran = 77.5%`, `Self-Efficacy = 2.75`
- **Fuzzifikasi:**
  - IPK (`2.95`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = 1.0000$, $\mu_{\text{Tinggi}} = 0$
  - Kehadiran (`77.5%`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = 1.0000$, $\mu_{\text{Tinggi}} = 0$
  - Self-Efficacy (`2.75`): $\mu_{\text{Rendah}} = 0$, $\mu_{\text{Sedang}} = 1.0000$, $\mu_{\text{Tinggi}} = 0$
- **Aturan Aktif & Inversi:**
  - Hanya **Rule #14** (`Sedang, Sedang, Sedang -> Prioritas Tinggi [50..100]`): $\alpha_{14} = 1.0000$, $z_{14} = 50 + 50(1.0) = 100.0000$
- **Defuzzifikasi:** $\sum \alpha_i z_i = 100.0000$, $\sum \alpha_i = 1.0000$, $Z^* = \mathbf{100.00}$
- **Kategori Output:** `Tinggi` ($Z^* > 65.0$; sub-band `82–100 Prioritas Intensif`).
- **Catatan Validasi Kritis:** Secara substantif akademik, mahasiswa dengan kondisi tepat di pusat `Sedang` (`IPK=2.95, Kehadiran=77.5%, SE=2.75`) seharusnya tidak memperoleh skor prioritas puncak `100.00` yang sama persis dengan kasus terparah (`0.00, 0.0%, 1.00`). Anomali ini terjadi karena ketiadaan konsekuen ketiga `Prioritas Sedang` dan pemetaan `riskScore = 3 -> highPriority`.

### Simulasi 3 — Mahasiswa Membutuhkan Perhatian
- **Input Awal:** `IPK = 2.20`, `Kehadiran = 62.5%`, `Self-Efficacy = 2.00`
- **Fuzzifikasi:**
  - IPK (`2.20`): $\mu_{\text{Rendah}} = \dfrac{2.75 - 2.20}{2.75 - 2.00} = \dfrac{0.55}{0.75} = 0.7333$, $\mu_{\text{Sedang}} = 0$, $\mu_{\text{Tinggi}} = 0$
  - Kehadiran (`62.5%`): $\mu_{\text{Rendah}} = \dfrac{75.0 - 62.5}{75.0 - 55.0} = \dfrac{12.5}{20.0} = 0.6250$, $\mu_{\text{Sedang}} = 0$, $\mu_{\text{Tinggi}} = 0$
  - Self-Efficacy (`2.00`): $\mu_{\text{Rendah}} = \dfrac{2.50 - 2.00}{2.50 - 1.75} = \dfrac{0.50}{0.75} = 0.6667$, $\mu_{\text{Sedang}} = 0$, $\mu_{\text{Tinggi}} = 0$
- **Aturan Aktif & Inversi:**
  - Hanya **Rule #1** (`Rendah, Rendah, Rendah -> Prioritas Tinggi [50..100]`):
    - $\alpha_1 = \min(0.7333,\; 0.6250,\; 0.6667) = 0.6250$
    - $z_1 = 50.0 + 50.0 \times 0.6250 = 81.2500$
- **Defuzzifikasi:**
  - Pembilang $\sum \alpha_i z_i = 0.6250 \times 81.2500 = 50.78125$
  - Penyebut $\sum \alpha_i = 0.6250$
  - $Z^* = \dfrac{50.78125}{0.6250} = \mathbf{81.2500}$ $\to$ tampilan UI: **`81.25`**
- **Kategori Output:** `Tinggi` ($Z^* > 65.0$; sub-band `65–82 Prioritas Segera`). *(Batas kategori masih perlu validasi).*

---

## 17. Validasi dengan Source Code dan Pengujian

Hasil verifikasi eksekusi test read-only yang dijalankan pada sesi audit ini:
1. **Advisight (`flutter test test/features/fuzzy_tsukamoto/`):** **19/19 test lulus** (termasuk `tsukamoto_engine_test.dart`, `evaluate_fuzzy_tsukamoto_usecase_test.dart`, dan `mentoring_guidance_helper_test.dart`).
   - Memverifikasi kesesuaian 27 aturan, aktivasi individual tiap aturan pada $\alpha = 1.0$, 56 *golden test vectors* dari `test/fixtures/akademikft_golden.json` dalam toleransi `1e-12`, batas kategori `35.0` & `65.0`, penjagaan `noActiveRules`, dan penolakan input `NaN`/`Infinity`/skala `0–100`.
2. **AkademikFT (`flutter test test/domain/fuzzy/ test/domain/guidance/ test/repositories/`):** **19/19 test lulus**.
3. **Catatan Ketidaksinkronan Dokumentasi/Test yang Ditemukan (Tidak Diubah):**
   - `akademikft/test/domain/fuzzy/tsukamoto_engine_test.dart` baris 10 & 28 menguji `LeftShoulderMF(2.25, 2.75)` dan `TriangularMF(2.25, 3.00, 3.50)` sebagai contoh terisolasi, sedangkan `TsukamotoConfig.simulationDraft` memakai `(2.00, 2.75)` dan `(2.35, 2.95, 3.50)` (bergeser agar cocok dengan aturan *overlap 10%* dan juga sedikit berbeda dari grafik ilustrasi latihan pada `KK1178_P8_fuzzy.pdf` slide 42 yang memakai `2.25` dan `2.85`).
   - `akademikft/lib/domain/fuzzy/tsukamoto_config.dart` memiliki docstring `PRELIMINARY SIMULATION VALUES ONLY` + `TODO(research)`, sedangkan salinannya di Advisight (`advisight/lib/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart`) menghapus catatan peringatan tersebut dan menyetel `isSimulationMode = false`.
   - `public.instruments.reference_title` mencatat judul `"The Indonesian Academic Self-Efficacy Scale (TIASS): Development and Psychometric Evaluation among Undergraduate Students"`, sedangkan artikel terbitan `10.14710/jp.23.2.154-175` berjudul `"Testing psychometric property on the Indonesian Academic Self-Efficacy Scale (TIASS)"`.

---

## 18. Daftar Parameter yang Belum Memiliki Dasar Ilmiah

Parameter berikut berstatus **`UNVERIFIED`** atau **`EMPIRICAL JUSTIFICATION REQUIRED`** dan **tidak boleh diklaim** berasal dari jurnal pada naskah ilmiah sebelum divalidasi:

1. **Seluruh angka pembentuk kurva Kehadiran** selain ambang regulasi `75%`: `55.0`, `65.0`, `77.5`, `80.0`, `90.0`, `95.0`.
2. **Seluruh angka pembentuk kurva IPK** selain titik acuan regulasi `2.75` dan `3.50`: `2.00`, `2.35`, `2.95`, `3.10`, `3.60`.
3. **Seluruh angka pembentuk kurva Academic Self-Efficacy**: `1.75`, `2.20`, `2.75`, `2.95`, `3.25`, `3.40` (serta penggunaan `2.50` sebagai `zeroStart` himpunan `Rendah`, bukan titik pusat `Sedang`).
4. **Konvensi aturan internal lebar overlap `10%`** (`0.40` IPK, `10.0%` Kehadiran, `0.30` Self-Efficacy).
5. **Desain 2 himpunan konsekuen monoton** `[0, 50]` & `[50, 100]` tanpa himpunan konsekuen tengah `Prioritas Sedang`.
6. **Skema pembobotan aturan (`Rendah=2, Sedang=1, Tinggi=0`) dan cut-off `>= 3`** untuk seluruh 27 aturan (terutama Rule #14).
7. **Ambang klasifikasi output `Z*`** (`35.0` & `65.0`) serta **6 sub-rentang panduan** (`15.0`, `35.0`, `50.0`, `65.0`, `82.0`) dan sub-ambang heuristik pada `MentoringGuidanceHelper` (`gpa < 2.50`, `att < 85.0`, `eff < 2.50`, `eff < 3.0`).
8. **Syarat kelengkapan `4 semester`** (`completed_semesters == 4`) sebagai pembatas analisis (keputusan desain studi AkademikQ, bukan standar umum advising lintas semester awal).

---

## 19. Rekomendasi Penelitian Lanjutan

1. **Validasi Pakar (Dosen PA) & Pengisian Kuesioner Rule Base (27 Aturan):** Minta minimal 3–5 Dosen PA meninjau setiap kombinasi 27 aturan dan batas kategori `Rendah/Sedang/Tinggi` pada ketiga variabel untuk menggantikan label `simulationDraft`.
2. **Perbaikan Desain Konsekuen & Mengatasi Anomali R14:** Uji model alternatif dengan **3 tingkat konsekuen** (atau pemetaan bobot konsekuen yang menjaga sifat monoton terhadap perburukan input, serta mengevaluasi agar kondisi `Sedang–Sedang–Sedang` tidak menghasilkan $Z^* = 100.00$).
3. **Kalibrasi Empiris pada Dataset Responden AkademikQ:** Gunakan data aktual (`respondents`, `v_respondent_research_data`, `assessment_answers`) untuk mengevaluasi distribusi IPK, Kehadiran, dan skor TIASS (termasuk penghitungan norma hipotetik vs norma empirik Azwar untuk TIASS 16 butir), lalu bandingkan metode penentuan batas kurva melalui **analisis sensitivitas**.
4. **Pengujian Validitas Konkuren Terhadap Keputusan PA:** Bandingkan peringkat prioritas hasil Fuzzy Tsukamoto dengan penetapan prioritas manual Dosen PA (misalnya menggunakan *Spearman rank correlation* atau *weighted Cohen's kappa*) untuk memvalidasi cut-off output (`35` dan `65`).
5. **Sinkronisasi Status Model (`isSimulationMode`):** Sebelum validasi pakar/empiris selesai, nyatakan secara eksplisit dalam naskah akademik bahwa parameter `v1.0` adalah konfigurasi prototipe/awal yang akan atau sedang dikalibrasi.

---

## 20. Kesimpulan Akademik

1. **Keandalan Rekayasa Perangkat Lunak Terbukti:** Secara implementasi komputasional, mesin Fuzzy Tsukamoto di AkademikFT dan Advisight bekerja dengan benar, bersih, aman terhadap `null`/divisi nol, konsisten pada 56 *golden vectors* (toleransi `1e-12`), serta teruji penuh (`19/19` unit test lulus di kedua repositori).
2. **Validitas Akademik Terbagi Dua:**
   - **Terdukung kuat oleh literatur:** Pemilihan 3 variabel (`IPK`, `Kehadiran`, `Academic Self-Efficacy`), domain masing-masing variabel, instrumen adaptasi TIASS (Darmayanti et al., 2024), serta kerangka matematis metode Tsukamoto (Tsukamoto, 1979; Kusumadewi & Purnomo, 2010).
   - **Belum memiliki dasar ilmiah memadai:** Angka spesifik batas kurva (selain rujukan batas krisis `2.75`, `3.50`, `75%`), aturan overlap `10%`, pembobotan 27 aturan (`riskScore >= 3`), desain 2 konsekuen monoton (yang menyebabkan anomali $Z^* = 100.0$ pada kasus `Sedang–Sedang–Sedang`), serta cut-off output `35.0` dan `65.0`.
3. **Kesimpulan Utama untuk Skripsi / Publikasi:** Keberhasilan program dan lulusnya seluruh unit test **tidak otomatis memvalidasi nilai parameter fuzzy**. Oleh karena itu, dalam penulisan skripsi atau artikel ilmiah, parameter `TsukamotoConfig.simulationDraft` harus diposisikan secara jujur sebagai **konfigurasi awal/simulasi**, dan wajib dilengkapi tahapan **validasi pakar (Dosen PA), analisis distribusi empiris, serta perbaikan desain konsekuen untuk Rule #14** apabila model akan diklaim sebagai sistem pendukung keputusan yang tervalidasi secara ilmiah.
