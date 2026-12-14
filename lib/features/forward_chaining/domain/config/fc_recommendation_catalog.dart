import '../entities/fc_models.dart';

/// Recommendation catalog for `DefaultKnowledgeBase.simulationDraft` v1.0,
/// ported verbatim from AkademikFC.
class FcRecommendationCatalog {
  const FcRecommendationCatalog._();

  static const List<Recommendation> v1Recommendations = [
    Recommendation(
      code: 'REC_KONSULTASI_TERPADU',
      title: 'Konsultasi Akademik Terpadu Prioritas',
      category: 'Konsultasi Terpadu',
      description: 'Data akademik menunjukkan kebutuhan evaluasi menyeluruh bersama Dosen PA mencakup capaian studi, kehadiran, dan kepercayaan diri akademik.',
      actionSteps: [
        'Jadwalkan sesi bimbingan tatap muka bersama Dosen PA dalam 1–2 minggu.',
        'Tinjau mata kuliah dengan capaian rendah dan rencana perbaikan studi.',
        'Identifikasi kendala akademik maupun non-akademik secara suportif tanpa menghakimi.',
      ],
      triggerFactCode: 'GOAL_KONSULTASI_TERPADU',
      priorityOrder: 10,
    ),
    Recommendation(
      code: 'REC_EVALUASI_AKADEMIK',
      title: 'Evaluasi Kinerja & Rencana Studi',
      category: 'Evaluasi Akademik',
      description: 'IPK berada di bawah 2.75 sehingga mahasiswa disarankan meninjau ulang capaian mata kuliah dan strategi penyelesaian studi bersama Dosen PA.',
      actionSteps: [
        'Review transkrip nilai semester 1–4 untuk memetakan mata kuliah yang perlu diperkuat atau diulang.',
        'Prioritaskan pendampingan pada mata kuliah inti atau prasyarat dalam paket semester berjalan.',
        'Susun target capaian IPK realistis bersama Dosen PA.',
      ],
      triggerFactCode: 'GOAL_EVALUASI_AKADEMIK',
      priorityOrder: 20,
    ),
    Recommendation(
      code: 'REC_PEMANTAUAN_KEHADIRAN',
      title: 'Pemantauan Kehadiran & Keterlibatan Perkuliahan',
      category: 'Pemantauan Kehadiran',
      description: 'Rata-rata kehadiran berada di bawah standar 75%. Perlu klarifikasi dan pemantauan berkala agar mahasiswa memenuhi syarat evaluasi perkuliahan.',
      actionSteps: [
        'Klarifikasi kendala kehadiran secara objektif (jadwal, kesehatan, transportasi, atau pekerjaan).',
        'Lakukan pemantauan presensi setiap pertengahan semester.',
        'Koordinasikan dengan dosen pengampu bila ada ketentuan batas minimal kehadiran UAS.',
      ],
      triggerFactCode: 'GOAL_PEMANTAUAN_KEHADIRAN',
      priorityOrder: 30,
    ),
    Recommendation(
      code: 'REC_STRATEGI_BELAJAR',
      title: 'Pendampingan Strategi Belajar Akademik',
      category: 'Strategi Belajar',
      description: 'Kehadiran perkuliahan memenuhi standar, namun IPK masih perlu perhatian. Pendampingan difokuskan pada efektivitas metode belajar dan persiapan evaluasi.',
      actionSteps: [
        'Evaluasi cara mencatat, mengulang materi, dan persiapan kuis/ujian.',
        'Arahkan mahasiswa mengikuti asistensi atau kelompok belajar terarah.',
        'Pantau hasil evaluasi tengah semester (UTS) lebih awal.',
      ],
      triggerFactCode: 'GOAL_STRATEGI_BELAJAR',
      priorityOrder: 40,
    ),
    Recommendation(
      code: 'REC_DUKUNGAN_SELF_EFFICACY',
      title: 'Penguatan Kepercayaan Diri Akademik',
      category: 'Self-Efficacy Akademik',
      description: 'Skor Academic Self-Efficacy berada di bawah titik tengah skala (< 2.50). Mahasiswa dapat dibantu membangun keyakinan diri dalam menyelesaikan tugas akademik.',
      actionSteps: [
        'Berikan umpan balik bertahap dan konstruktif atas tugas atau kemajuan studi.',
        'Dorong keterlibatan bertahap dalam diskusi kelas dan konsultasi rutin dengan Dosen PA.',
        'Perhatikan skor dimensi TIASS terendah mahasiswa sebagai bahan diskusi bimbingan.',
      ],
      triggerFactCode: 'GOAL_DUKUNGAN_SELF_EFFICACY',
      priorityOrder: 50,
    ),
    Recommendation(
      code: 'REC_PEMELIHARAAN_PRESTASI',
      title: 'Pemeliharaan Capaian & Pengayaan Akademik',
      category: 'Pemeliharaan & Pengayaan',
      description: 'Indikator IPK, kehadiran, dan kepercayaan diri akademik berada pada kondisi baik/cukup stabil. Pendampingan diarahkan pada pemeliharaan konsistensi.',
      actionSteps: [
        'Pertahankan ritme belajar dan kehadiran yang sudah baik.',
        'Arahkan mahasiswa pada kegiatan pengayaan seperti asisten praktikum, riset dosen, atau lomba akademik.',
        'Lakukan konsultasi rutin terjadwal setiap awal semester.',
      ],
      triggerFactCode: 'GOAL_PEMELIHARAAN_PRESTASI',
      priorityOrder: 60,
    ),
  ];
}
