# Tinjauan Literatur Ilmiah — Variabel, Parameter, dan Metode Fuzzy Tsukamoto Advisight / AkademikFT

**Mode Audit:** Read-Only (Dokumentasi & Validasi Literatur)  
**Tanggal Penyusunan:** 2026-12-16  
**Proyek yang Diaudit:** `akademikft` & `advisight`  

> **Prinsip Kejujuran Akademik:** Setiap referensi dalam dokumen ini telah diverifikasi melalui metadata sumber kode/basis data lokal (`public.instruments`, `MentoringGuidanceHelper`, `KK1178_P8_fuzzy.pdf`) maupun penelusuran pustaka ilmiah daring. Jika suatu referensi hanya mendukung **konsep variabel**, **regulasi umum**, atau **pendekatan metode**, tetapi **tidak mendukung angka parameter kurva/ambang spesifik**, keterbatasan tersebut dinyatakan secara eksplisit. Tidak ada angka parameter yang dibenarkan secara *post-hoc* menggunakan jurnal yang kebetulan memakai angka mirip pada domain berbeda.

---

## Ringkasan Peta Dukungan Literatur

| Kelompok Kajian | Topik Utama | Mendukung Konsep / Variabel | Mendukung Domain / Skala | Mendukung Parameter Kurva / Ambang Spesifik | Mendukung Rule Base (27 Aturan) |
|---|---|---|---|---|---|
| **A. Absensi Akademik** | Hubungan kehadiran–IPK & syarat minimum ujian 75% | Ya (kuat) | Ya (`0–100%`) | Parsial (hanya titik batas regulasi `75%`, bukan kurva `55/65/77.5/80/90/95`) | Tidak langsung |
| **B. IPK** | Standar predikat kelulusan nasional & evaluasi performa | Ya (kuat) | Ya (`0.00–4.00`) | Parsial (selaras konsep batas `2.75` & `3.50`, tetapi tidak mendukung angka `2.00`, `2.35`, `2.95`, `3.10`, `3.60`) | Tidak langsung |
| **C. Academic Self-Efficacy** | Social Cognitive Theory, skala TIASS (Likert 1–4), & norma skor psikometri | Ya (kuat) | Ya (skala instrumen `1–4` / rata-rata `1.00–4.00`) | Tidak mendukung angka kurva `1.75/2.20/2.50/2.75/2.95/3.25/3.40` (perlu kalibrasi empiris/norma TIASS) | Tidak |
| **D. Metode Fuzzy Tsukamoto** | Teori himpunan fuzzy, fungsi monoton, invers $z_i$, rata-rata terbobot | Ya (kuat — fondasi matematis) | Ya (`[0, 1]` keanggotaan) | Tidak (parameter bersifat domain-dependent; harus ditentukan pakar/data) | Tidak |
| **E. Referensi Pembanding & Advising** | Implementasi Fuzzy Tsukamoto di bidang akademik, EWS, MTSS, & NACADA | Ya (mendukung pendekatan & intervensi bertingkat) | Kontekstual | Tidak (parameter & 27 aturan/ambang `35/65` berasal dari rancangan internal peneliti) | Tidak |

---

## Kelompok A — Absensi Akademik Mahasiswa

### A.1. Credé, Roch, & Kieszczynka (2010) — Meta-Analisis Kehadiran Perkuliahan
- **Sitasi Lengkap:** Credé, M., Roch, S. G., & Kieszczynka, U. M. (2010). Class attendance in college: A meta-analytic review of the relationship of class attendance with grades and student characteristics. *Review of Educational Research*, 80(2), 272–295.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.3102/0034654310362998
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Pemilihan **kehadiran perkuliahan** sebagai variabel prediktor penting performa akademik dan IPK. Meta-analisis ini menunjukkan bahwa kehadiran kelas memiliki korelasi yang kuat dengan nilai mata kuliah dan IPK mahasiswa, sering kali melampaui prediktor tradisional seperti skor tes standar atau kebiasaan belajar.
  - **Yang TIDAK didukung (Keterbatasan):** Penelitian ini tidak menetapkan parameter kurva keanggotaan fuzzy seperti `flatEnd = 55.0`, `zeroStart = 75.0`, `peak = 77.5`, `zeroEnd = 80.0`, `right = 90.0`, atau `flatStart = 95.0`. Hubungan yang dikaji bersifat korelasional kontinu, bukan partisi tiga himpunan fuzzy (`Rendah`, `Sedang`, `Tinggi`).

### A.2. Regulasi Akademik Perguruan Tinggi Indonesia — Ambang Minimum Kehadiran 75% untuk Syarat Ujian
- **Rujukan Regulasi/Pedoman Akademik Institusi:** Ketentuan umum penyelenggaraan perkuliahan di perguruan tinggi Indonesia (misalnya Pedoman/Peraturan Akademik Universitas Indonesia — Fakultas Teknik & Fakultas Ekonomi dan Bisnis, merujuk Peraturan Rektor UI; akses publik: https://eng.ui.ac.id / `ui.ac.id` peraturan akademik kehadiran 75%).
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:**
    - Domain persentase kehadiran `0–100%`.
    - Konsep bahwa kehadiran **di bawah 75%** merupakan ambang kritis yang berisiko menggugurkan hak mengikuti Ujian Akhir Semester (UAS). Dalam kode sumber (`MentoringGuidanceHelper` baris 319–322 dan `FactThresholdConfig` baris 23–24), angka `75.0%` digunakan secara eksplisit dengan alasan operasional syarat ujian ini.
    - Dalam `TsukamotoConfig.simulationDraft`, titik `zeroStart = 75.0` pada himpunan `Kehadiran Rendah` menandai batas akhir kehadiran dianggap memiliki derajat keanggotaan pada kategori `Rendah`.
  - **Yang TIDAK didukung (Keterbatasan):** Regulasi universitas umumnya bersifat **ambang tegas (crisp binary threshold)** (`< 75%` vs `≥ 75%`), sehingga tidak memberikan justifikasi resmi bagi titik `55.0%`, `65.0%`, `77.5%`, `80.0%`, `90.0%`, maupun `95.0%`, dan setiap perguruan tinggi memiliki SOP dispensasi yang bisa berbeda (misal batas 75% atau 80%).

---

## Kelompok B — Indeks Prestasi Kumulatif (IPK)

### B.1. Permendikbudristek Nomor 53 Tahun 2023 — Penjaminan Mutu Pendidikan Tinggi (Predikat Kelulusan IPK)
- **Sitasi Lengkap:** Kementerian Pendidikan, Kebudayaan, Riset, dan Teknologi Republik Indonesia. (2023). *Peraturan Menteri Pendidikan, Kebudayaan, Riset, dan Teknologi Republik Indonesia Nomor 53 Tahun 2023 tentang Penjaminan Mutu Pendidikan Tinggi*. Jakarta: Kemendikbudristek (juga terarsip pada JDIH BPK RI: https://peraturan.bpk.go.id).
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:**
    - Penggunaan **IPK pada skala 0.00–4.00** sebagai indikator standar capaian akademik mahasiswa di Indonesia.
    - Acuan batas kategorisasi predikat akademik resmi untuk program Diploma/Sarjana, yaitu **Memuaskan (2,76–3,00)**, **Sangat Memuaskan (3,01–3,50)**, dan **Pujian / Cum Laude (> 3,50)**.
    - Titik-titik pada `TsukamotoConfig` untuk IPK (`zeroStart = 2.75` untuk akhir bahu kiri `Rendah`, `right = 3.50` untuk batas atas segitiga `Sedang`) secara konseptual dekat dengan batas predikat SN-Dikti/Permendikbudristek 53/2023 (`< 2.76` / `2.75` dan `3.50`), sebagaimana juga dicatat secara eksplisit dalam `FactThresholdConfig` (`akademikfc` & `advisight`).
  - **Yang TIDAK didukung (Keterbatasan):** Regulasi tersebut mengatur predikat kelulusan dengan batas tegas (*crisp*), bukan derajat keanggotaan fuzzy. Angka spesifik `flatEnd = 2.00`, `left = 2.35`, `peak = 2.95`, `zeroEnd = 3.10`, dan `flatStart = 3.60` **tidak tercantum** dalam Permendikbudristek No. 53 Tahun 2023; nilai-nilai tersebut muncul dari penyesuaian kurva internal (termasuk pergeseran dari slide ajar `KK1178_P8_fuzzy.pdf` demi aturan rancangan `overlap 10% = 0.40`). Selain itu, predikat IPK pada regulasi berlaku untuk status akhir/kelulusan, sementara mahasiswa aktif semester awal/menengah bisa memiliki dinamika distribusi IPK tersendiri.

### B.2. Richardson, Abraham, & Bond (2012) — Meta-Analisis Korelat Psikologis dan IPK Mahasiswa
- **Sitasi Lengkap:** Richardson, M., Abraham, C., & Bond, R. (2012). Psychological correlates of university students' academic performance: A systematic review and meta-analysis. *Psychological Bulletin*, 138(2), 353–387.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.1037/a0026838
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Menempatkan **IPK** sebagai ukuran kriteria utama performa akademik universitas sekaligus menunjukkan bahwa faktor non-kognitif—khususnya **academic self-efficacy** dan regulasi usaha (*effort regulation*)—berkorelasi signifikan dengan IPK (dalam tinjauan 241 dataset dengan 50 korelat). Temuan ini memperkuat alasan ilmiah mengapa Advisight menggabungkan indikator capaian hasil (**IPK**), indikator perilaku belajar (**Kehadiran**), dan indikator psikologis (**Academic Self-Efficacy**).
  - **Yang TIDAK didukung (Keterbatasan):** Meta-analisis ini tidak mendefinisikan batas himpunan fuzzy IPK maupun Self-Efficacy.

---

## Kelompok C — Academic Self-Efficacy & Pengukuran Skala Psikologi

### C.1. Bandura (1997) — Teori Kognitif Sosial & Konsep Self-Efficacy
- **Sitasi Lengkap:** Bandura, A. (1997). *Self-Efficacy: The Exercise of Control*. New York: W. H. Freeman and Company. ISBN: 978-0716726265 (hardcover) / 978-0716728504 (paperback).
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Landasan teoretis bahwa efikasi diri memengaruhi pilihan aktivitas, besarnya usaha, ketekunan saat menghadapi kesulitan akademik, dan daya tahan terhadap stres studi; dikutip langsung di `MentoringGuidanceHelper` (`akademikft` & `advisight`).
  - **Yang TIDAK didukung (Keterbatasan):** Tidak menetapkan skala 1–4 maupun batas fuzzy `1.75 / 2.20 / 2.50 / 2.75 / 2.95 / 3.25 / 3.40`.

### C.2. Zajacova, Lynch, & Espenshade (2005) — Self-Efficacy, Stres, dan Keberhasilan Akademik Perguruan Tinggi
- **Sitasi Lengkap:** Zajacova, A., Lynch, S. M., & Espenshade, T. J. (2005). Self-efficacy, stress, and academic success in college. *Research in Higher Education*, 46(6), 677–706.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.1007/s11162-004-4139-z
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Kerangka teoretis efikasi diri akademik dalam konteks tugas perkuliahan, interaksi kelas, dan manajemen beban belajar di perguruan tinggi (yang menjadi dasar pengembangan TIASS oleh Darmayanti et al., 2024).
  - **Yang TIDAK didukung (Keterbatasan):** Menggunakan skala keyakinan 0–10 pada instrumen aslinya (bukan Likert 1–4), sehingga tidak mendukung batas angka fuzzy pada domain `1.00–4.00`.

### C.3. Darmayanti, Meyrinda, Anggraini, Utami, Martha, Faizah, Maulina, & Seniati (2024) — Instrumen TIASS (*The Indonesian Academic Self-Efficacy Scale*)
- **Sitasi Lengkap:** Darmayanti, K. K. H., Meyrinda, J., Anggraini, E., Utami, A. N., Martha, A. S. D., Faizah, L., Maulina, D., & Seniati, A. N. L. (2024). Testing psychometric property on the Indonesian Academic Self-Efficacy Scale (TIASS). *Jurnal Psikologi* (Universitas Diponegoro), 23(2), 154–175.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.14710/jp.23.2.154-175 *(tercatat langsung pada tabel `public.instruments` di database Supabase AkademikQ sebagai rujukan instrumen v1.0)*.
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:**
    - Pemilihan konstruk **Academic Self-Efficacy** yang divalidasi secara psikometrik untuk mahasiswa Indonesia (menggunakan Classical Test Theory dan Model Rasch).
    - Struktur 4 dimensi yang diadaptasi dalam `public.questions` (`Interaksi Lingkungan Kampus`, `Pengelolaan Tugas di Luar Kelas`, `Partisipasi di Dalam Kelas`, dan `Keseimbangan Kuliah & Pribadi`) dengan 16 butir pertanyaan aktif dan skala respons **Likert 1–4** (`STS=1`, `TS=2`, `S=3`, `SS=4`).
  - **Yang TIDAK didukung / Catatan Penting:**
    - Judul pada `public.instruments.reference_title` (`"The Indonesian Academic Self-Efficacy Scale (TIASS): Development and Psychometric Evaluation among Undergraduate Students"`) sedikit berbeda redaksional dari judul terbitan resmi jurnal (`"Testing psychometric property on the Indonesian Academic Self-Efficacy Scale (TIASS)"`), meskipun DOI (`10.14710/jp.23.2.154-175`), penulis pertama, tahun, jurnal, volume, dan halaman sama.
    - Instrumen di database bersifat **adaptasi** (16 item aktif, seluruh `is_reverse_scored = FALSE`). Selain itu, studi psikometri TIASS tidak menetapkan batas keanggotaan fuzzy (`1.75`, `2.20`, `2.50`, `2.75`, `2.95`, `3.25`, `3.40`) pada rata-rata skor Likert `1.00–4.00`.

### C.4. Azwar (2012 / Edisi Revisi) — Penyusunan Skala Psikologi & Penyusunan Norma Kategorisasi Skor
- **Sitasi Lengkap:** Azwar, S. (2012). *Penyusunan Skala Psikologi* (Edisi 2). Yogyakarta: Pustaka Pelajar.
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:**
    - Landasan psikometri mengenai skala Likert **4 kategori** tanpa kategori netral (*forced choice*) untuk menghindari kecenderungan jawaban tengah, serta penggunaan label respons **"Sesuai – Tidak Sesuai"** (`STS`, `TS`, `S`, `SS`) untuk pernyataan kondisi/perilaku diri.
    - Prosedur baku kategorisasi skor menjadi 3 jenjang (`Rendah`, `Sedang`, `Tinggi`) menggunakan **statistik hipotetik** ($M = \frac{1}{2}(X_{\max}+X_{\min})$, $SD = \frac{1}{6}(X_{\max}-X_{\min})$) atau **statistik empirik** dari data sampel.
  - **Implikasi Kritis terhadap Angka Saat Ini:** Jika rumus norma 3 kategori hipotetik Azwar diterapkan secara matematis pada rata-rata skala `1.00–4.00` (yang ekuivalen dengan $X_{\min}=1.00$, $X_{\max}=4.00$), maka:
    - $M_{\text{hipotetik}} = \frac{1 + 4}{2} = 2.50$
    - $SD_{\text{hipotetik}} = \frac{4 - 1}{6} = 0.50$
    - Batas **Rendah**: $< M - 1\,SD = 2.50 - 0.50 = 2.00$
    - Batas **Sedang**: $2.00 \le X < 3.00$
    - Batas **Tinggi**: $\ge M + 1\,SD = 2.50 + 0.50 = 3.00$
    - Perbandingan menunjukkan bahwa parameter `TsukamotoConfig.simulationDraft` untuk Self-Efficacy (`flatEnd = 1.75`, `zeroStart = 2.50`, `left = 2.20`, `peak = 2.75`, `right = 3.25`, `zeroEnd = 2.95`, `flatStart = 3.40`) **bergeser ke kanan** dibanding titik tengah hipotetik `2.50` (puncak `Sedang` diletakkan di `2.75`, bukan `2.50`, dan batas bawah `Rendah` penuh di `1.75`, bukan `2.00`). Pergeseran tersebut belum terdokumentasi alasannya di kode maupun literatur proyek.

---

## Kelompok D — Teori Dasar & Metodologi Fuzzy Tsukamoto

### D.1. Zadeh (1965) — Teori Dasar Himpunan Fuzzy
- **Sitasi Lengkap:** Zadeh, L. A. (1965). Fuzzy sets. *Information and Control*, 8(3), 338–353.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.1016/S0019-9958(65)90241-X
- **Relevansi:** Fondasi matematis himpunan fuzzy, fungsi keanggotaan $\mu_A(x) \in [0, 1]$, serta operasi himpunan (intersection/min, union/max).

### D.2. Tsukamoto (1979) — Metode Penalaran Fuzzy Tsukamoto
- **Sitasi Lengkap:** Tsukamoto, Y. (1979). An approach to fuzzy reasoning method. Dalam M. M. Gupta, R. K. Ragade, & R. R. Yager (Eds.), *Advances in Fuzzy Set Theory and Applications* (hlm. 137–149). Amsterdam / New York: North-Holland Publishing Company.
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Mekanisme inferensi Tsukamoto di mana setiap konsekuen aturan `IF-THEN` direpresentasikan oleh fungsi keanggotaan **monoton** sehingga nilai tegas $z_i$ dapat diinversikan secara langsung dari $\alpha$-predikat aturan ($\alpha_i$), kemudian diagregasi menggunakan rata-rata terbobot (*weighted average*):
    $$Z^* = \frac{\sum_{i=1}^{n} \alpha_i \cdot z_i}{\sum_{i=1}^{n} \alpha_i}$$
  - **Yang TIDAK didukung:** Tidak menentukan jumlah variabel, batas himpunan fuzzy domain akademik, maupun jumlah himpunan output.

### D.3. Kusumadewi & Purnomo (2004 / Edisi 2 2010) — Aplikasi Logika Fuzzy untuk Pendukung Keputusan
- **Sitasi Lengkap:** Kusumadewi, S., & Purnomo, H. (2010). *Aplikasi Logika Fuzzy untuk Pendukung Keputusan* (Edisi 2). Yogyakarta: Graha Ilmu. ISBN: 978-979-756-632-6 (Edisi 1, 2004: ISBN 979-3289-50-3).
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Rujukan metodologis baku di Indonesia untuk perancangan Sistem Inferensi Fuzzy (Tsukamoto, Mamdani, Sugeno), meliputi bentuk kurva linear naik, linear turun, segitiga, dan trapesium, operator `MIN` pada konjungsi `AND`, perhitungan nilai $z_i$ pada himpunan monoton, serta rumus rata-rata terbobot. Format rumus dan ilustrasi pada bahan ajar lokal `KK1178_P8_fuzzy.pdf` sejalan dengan konvensi buku ini.
  - **Yang TIDAK didukung:** Angka-angka spesifik domain akademik pada `TsukamotoConfig` tidak berasal dari buku ini.

### D.4. Klir & Yuan (1995) dan Ross (2010) — Konstruksi Fungsi Keanggotaan & Sifat Partisi Fuzzy
- **Sitasi Lengkap:**
  1. Klir, G. J., & Yuan, B. (1995). *Fuzzy Sets and Fuzzy Logic: Theory and Applications*. Upper Saddle River, NJ: Prentice Hall PTR. ISBN: 978-0131011717 (ISBN-10: 0-13-101171-5).
  2. Ross, T. J. (2010). *Fuzzy Logic with Engineering Applications* (3rd ed.). Chichester / Hoboken, NJ: John Wiley & Sons. ISBN: 978-0470743768.
- **Relevansi terhadap Advisight / AkademikFT:**
  - **Yang didukung:** Prinsip teoretis konstruksi dan kalibrasi fungsi keanggotaan (melalui *expert intuition*, metode induktif/distribusi data, *rank ordering*, atau optimasi), serta syarat **kelengkapan cakupan domain** (*completeness*) dan **overlapping antar himpunan**.
  - **Temuan Penting terkait Teori Partisi Fuzzy:** Kedua referensi klasik menekankan peran kondisi partisi beraturan (*fuzzy partition* di mana $\sum_j \mu_j(x) = 1$ dan titik silang antarkurva berada pada $\mu = 0.50$ untuk kurva komplementer standar). Pada `TsukamotoConfig.simulationDraft`, aturan internal "`overlap 10%`" menghasilkan titik silang di $\mu \approx 0.23\text{–}0.38$ dan $\sum \mu(x) \in [0.40, 0.93]$ pada zona transisi — bukan partisi dengan $\sum \mu = 1$. Secara komputasi tetap valid karena $\sum \alpha_i > 0$ di seluruh domain, namun keputusan memakai *overlap 10%* belum memiliki rujukan teoretis di luar catatan kode.

---

## Kelompok E — Referensi Pembanding (Fuzzy Tsukamoto Akademik & Sistem Pendampingan)

### E.1. Aryanto, Syuhada, Putra, Mahardika, Jayanegara, & Sanjaya (2025) — Deteksi Kondisi Mahasiswa Menggunakan Logika Fuzzy Tsukamoto
- **Sitasi Lengkap:** Aryanto, F. H. D., Syuhada, A. F., Putra, F. P., Mahardika, S. P., Jayanegara, A. P., & Sanjaya, F. I. (2025). Deteksi tingkat stres mahasiswa dengan logika fuzzy Tsukamoto. *RIGGS: Journal of Artificial Intelligence and Digital Business*, 4(2), 3462–3471.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.31004/riggs.v4i2.1042
- **Aspek yang Didukung:** Pendekatan penggunaan **Fuzzy Tsukamoto** untuk mengevaluasi kondisi mahasiswa dari kombinasi indikator akademik dan psikososial/non-kognitif.
- **Keterbatasan:** Variabel dan himpunan spesifik (kualitas tidur, hubungan dosen-mahasiswa, dukungan sosial, lingkungan) serta parameter numeriknya berbeda dari Advisight dan tidak dapat disalin langsung.

### E.2. Sutisna, Yudono, Artiyasa, Narputo, & Jakfar (2025) — SPK Kondisi Mahasiswa dengan Variabel IPK & Kehadiran
- **Sitasi Lengkap:** Sutisna, M. G., Yudono, M. A. S., Artiyasa, M., Narputo, P., & Jakfar, A. E. (2025). Sistem pendukung keputusan tingkat stres mahasiswa dengan fuzzy Mamdani. *RIGGS: Journal of Artificial Intelligence and Digital Business*, 4(1), 255–264.
- **DOI / Tautan Terverifikasi:** https://doi.org/10.31004/riggs.v4i1.403
- **Aspek yang Didukung:** Penggunaan **IPK** dan **kehadiran** secara bersama dalam kerangka sistem pendukung keputusan berbasis logika fuzzy untuk menilai kondisi mahasiswa.
- **Keterbatasan:** Menggunakan metode **Mamdani** (bukan Tsukamoto) dan menyertakan variabel beban SKS, sehingga fungsi konsekuen, defuzzifikasi (centroid), dan batas parameter tidak mendukung angka spesifik `TsukamotoConfig`.

### E.3. Alhafiz & Sriani (2026) — Penerapan Logika Fuzzy Tsukamoto pada SPK Akademik Mahasiswa & Validasi Konsistensi Matematis
- **Sitasi Lengkap:** Alhafiz, M. R., & Sriani. (2026). Penerapan logika fuzzy Tsukamoto sebagai sistem pendukung keputusan penentuan mata kuliah pilihan mahasiswa ilmu komputer XYZ. *JURIKOM (Jurnal Riset Komputer)*, 13(1).
- **DOI / Tautan Terverifikasi:** https://doi.org/10.30865/jurikom.v13i1.9453
- **Aspek yang Didukung:** Penerapan metode Fuzzy Tsukamoto berbasis aturan `IF-THEN` untuk pengambilan keputusan akademik mahasiswa serta pola validasi kesesuaian perhitungan sistem terhadap perhitungan manual (dalam studi ini diukur dengan MAPE).
- **Keterbatasan:** Studi kasus dan variabel masukan (kompetensi bidang ilmu komputer) berbeda dari penentuan prioritas pendampingan PA.

### E.4. Studi Pembanding Lainnya (Fuzzy Logic dalam Evaluasi Akademik / Seleksi Mahasiswa)
1. **Media of Computer Science (2024/2025):** *A Decision Support Model for Scholarship Recipient Selection Based on Tsukamoto Fuzzy Logic*. *Media of Computer Science*. DOI: https://doi.org/10.69616/mcs.v2i1.225 — relevan sebagai pembanding penggunaan **IPK** dalam SPK Fuzzy Tsukamoto untuk pemeringkatan skor prioritas/kelayakan, tetapi variabel lain bersifat ekonomi (penghasilan & tanggungan).
2. **Repeater: Publikasi Teknik Informatika dan Jaringan (2026):** *Analisis Konsep Logika Fuzzy sebagai Pendukung Penilaian Prestasi Akademik Mahasiswa Universitas Asahan*. *Repeater*, 4(1), 80–89. DOI: https://doi.org/10.62951/repeater.v4i1.817 — relevan mendukung argumen bahwa logika fuzzy mengatasi kekakuan batas *crisp* dalam evaluasi akademik, namun menggunakan FIS **Mamdani** pada nilai ujian, tugas, dan keaktifan.

### E.5. Tinto (1993) & Kerangka Advisement / Early Warning System (MTSS & NACADA)
- **Sitasi Lengkap:** Tinto, V. (1993). *Leaving College: Rethinking the Causes and Cures of Student Attrition* (2nd ed.). Chicago, IL: University of Chicago Press. (Melengkapi kutipan konseptual `MTSS/EWS & NACADA` dalam `MentoringGuidanceHelper._buildLiteratureBasis`).
- **Aspek yang Didukung:** Model teoretis retensi dan integrasi akademik–sosial mahasiswa serta rasionalisasi intervensi bertingkat (*Tier 1: Universal/Preventif*, *Tier 2: Targeted/Terarah*, *Tier 3: Intensive/Proaktif*) yang menjadi dasar narasi rekomendasi `MentoringGuidanceHelper`.
- **Keterbatasan:** Tidak mendefinisikan skor numerik `15.0`, `35.0`, `50.0`, `65.0`, `82.0` sebagai batas cut-off sub-rentang di `MentoringGuidanceHelper`.

---

## Ringkasan Kesenjangan Bukti Ilmiah (*Evidence Gap Summary*)

1. **Tiga variabel input (`IPK`, `Kehadiran`, `Academic Self-Efficacy`) memiliki dasar literatur kuat**, ditopang oleh meta-analisis internasional (Credé et al., 2010; Richardson et al., 2012), teori kognitif sosial (Bandura, 1997; Zajacova et al., 2005), psikometri lokal tervalidasi (TIASS — Darmayanti et al., 2024), serta regulasi pendidikan tinggi Indonesia (Permendikbudristek No. 53 Tahun 2023 dan batas hadir minimum 75%).
2. **Domain variabel (`0.00–4.00`, `0–100%`, `1.00–4.00`) memiliki dasar resmi dan psikometrik yang valid.**
3. **Metode matematis Fuzzy Tsukamoto (kurva linear/segitiga, `min`, invers monoton, rata-rata terbobot) didukung penuh oleh literatur metodologis** (Zadeh, 1965; Tsukamoto, 1979; Kusumadewi & Purnomo, 2010).
4. **Sebaliknya, mayoritas parameter numerik spesifik**—terutama titik-titik pembentuk kurva (*overlap 10%*), aturan skoring risiko `2/1/0` dengan cut-off `>= 3` untuk 27 aturan, ketiadaan konsekuen ketiga `Prioritas Sedang`, serta cut-off kategori/sub-band output (`35`, `65`, `15`, `50`, `82`)—**belum memiliki dasar jurnal maupun validasi pakar/empiris**, dan secara eksplisit diakui dalam dokumentasi internal `akademikft` sebagai `PRELIMINARY SIMULATION VALUES ONLY`.
