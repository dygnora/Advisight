import '../entities/fc_models.dart';

/// Production rule base (`R01`–`R16`) for `DefaultKnowledgeBase.simulationDraft`
/// v1.0, ported verbatim from AkademikFC.
///
/// Rules `R17`–`R21` are excluded because Advisight is PA-only and does not
/// conduct live student guided interviews.
class FcRuleCatalog {
  const FcRuleCatalog._();

  static const List<ExpertRule> v1Rules = [
    // Tahap 1: Fakta Awal -> Fakta Turunan (DERIVED)
    ExpertRule(
      code: 'R01',
      name: 'Indikasi Evaluasi Prioritas',
      description: 'Jika IPK perlu perhatian dan kehadiran di bawah standar, maka muncul indikasi evaluasi prioritas.',
      conditions: ['IPK_PERLU_PERHATIAN', 'KEHADIRAN_DI_BAWAH_STANDAR'],
      conclusions: ['INDIKASI_EVALUASI_PRIORITAS'],
      priorityOrder: 10,
    ),
    ExpertRule(
      code: 'R02',
      name: 'Indikasi Pendampingan Strategi Studi',
      description: 'Jika IPK perlu perhatian namun kehadiran memenuhi standar, maka fokus ke strategi studi.',
      conditions: ['IPK_PERLU_PERHATIAN', 'KEHADIRAN_MEMENUHI_STANDAR'],
      conclusions: ['INDIKASI_PENDAMPINGAN_STRATEGI_STUDI'],
      priorityOrder: 20,
    ),
    ExpertRule(
      code: 'R03',
      name: 'Indikasi Pemantauan Kehadiran (IPK Cukup)',
      description: 'Jika IPK cukup tetapi kehadiran di bawah standar, maka perlu pemantauan kehadiran.',
      conditions: ['IPK_CUKUP', 'KEHADIRAN_DI_BAWAH_STANDAR'],
      conclusions: ['INDIKASI_PEMANTAUAN_KEHADIRAN'],
      priorityOrder: 30,
    ),
    ExpertRule(
      code: 'R04',
      name: 'Indikasi Pemantauan Kehadiran (IPK Tinggi)',
      description: 'Jika IPK tinggi tetapi kehadiran di bawah standar, tetap perlu klarifikasi kehadiran.',
      conditions: ['IPK_TINGGI', 'KEHADIRAN_DI_BAWAH_STANDAR'],
      conclusions: ['INDIKASI_PEMANTAUAN_KEHADIRAN'],
      priorityOrder: 40,
    ),
    ExpertRule(
      code: 'R05',
      name: 'Indikasi Dukungan Self-Efficacy',
      description: 'Jika skor rata-rata Self-Efficacy rendah, maka muncul indikasi dukungan kepercayaan diri akademik.',
      conditions: ['SE_RENDAH'],
      conclusions: ['INDIKASI_DUKUNGAN_SELF_EFFICACY'],
      priorityOrder: 50,
    ),
    ExpertRule(
      code: 'R06',
      name: 'Indikasi Kondisi Baik (SE Tinggi)',
      description: 'Jika IPK tinggi, kehadiran memenuhi standar, dan SE tinggi, maka kondisi akademik baik.',
      conditions: ['IPK_TINGGI', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_TINGGI'],
      conclusions: ['INDIKASI_KONDISI_BAIK'],
      priorityOrder: 60,
    ),
    ExpertRule(
      code: 'R07',
      name: 'Indikasi Kondisi Baik (SE Sedang)',
      description: 'Jika IPK tinggi, kehadiran memenuhi standar, dan SE sedang, maka kondisi akademik baik.',
      conditions: ['IPK_TINGGI', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG'],
      conclusions: ['INDIKASI_KONDISI_BAIK'],
      priorityOrder: 65,
    ),
    ExpertRule(
      code: 'R08',
      name: 'Indikasi Konsultasi Berkala (SE Tinggi)',
      description: 'Jika IPK cukup, kehadiran memenuhi standar, dan SE tinggi, maka cukup konsultasi berkala.',
      conditions: ['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_TINGGI'],
      conclusions: ['INDIKASI_KONSULTASI_BERKALA'],
      priorityOrder: 70,
    ),
    ExpertRule(
      code: 'R09',
      name: 'Indikasi Konsultasi Berkala (SE Sedang)',
      description: 'Jika IPK cukup, kehadiran memenuhi standar, dan SE sedang, maka cukup konsultasi berkala.',
      conditions: ['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG'],
      conclusions: ['INDIKASI_KONSULTASI_BERKALA'],
      priorityOrder: 75,
    ),

    // Tahap 2: Fakta Turunan -> Fakta Tujuan (GOAL)
    ExpertRule(
      code: 'R10',
      name: 'Rekomendasi Konsultasi Terpadu',
      description: 'Jika ada indikasi evaluasi prioritas sekaligus dukungan self-efficacy, rekomendasikan konsultasi terpadu.',
      conditions: [
        'INDIKASI_EVALUASI_PRIORITAS',
        'INDIKASI_DUKUNGAN_SELF_EFFICACY',
      ],
      conclusions: [
        'GOAL_KONSULTASI_TERPADU',
        'GOAL_EVALUASI_AKADEMIK',
        'GOAL_PEMANTAUAN_KEHADIRAN',
        'GOAL_DUKUNGAN_SELF_EFFICACY',
      ],
      priorityOrder: 100,
    ),
    ExpertRule(
      code: 'R11',
      name: 'Rekomendasi Evaluasi Prioritas',
      description: 'Jika ada indikasi evaluasi prioritas, rekomendasikan evaluasi kinerja dan pemantauan kehadiran.',
      conditions: ['INDIKASI_EVALUASI_PRIORITAS'],
      conclusions: ['GOAL_EVALUASI_AKADEMIK', 'GOAL_PEMANTAUAN_KEHADIRAN'],
      priorityOrder: 110,
    ),
    ExpertRule(
      code: 'R12',
      name: 'Rekomendasi Pendampingan Strategi Belajar',
      description: 'Jika ada indikasi pendampingan strategi studi, rekomendasikan evaluasi kinerja dan strategi belajar.',
      conditions: ['INDIKASI_PENDAMPINGAN_STRATEGI_STUDI'],
      conclusions: ['GOAL_EVALUASI_AKADEMIK', 'GOAL_STRATEGI_BELAJAR'],
      priorityOrder: 120,
    ),
    ExpertRule(
      code: 'R13',
      name: 'Rekomendasi Pemantauan Kehadiran',
      description: 'Jika ada indikasi pemantauan kehadiran, rekomendasikan pemantauan presensi.',
      conditions: ['INDIKASI_PEMANTAUAN_KEHADIRAN'],
      conclusions: ['GOAL_PEMANTAUAN_KEHADIRAN'],
      priorityOrder: 130,
    ),
    ExpertRule(
      code: 'R14',
      name: 'Rekomendasi Dukungan Self-Efficacy',
      description: 'Jika ada indikasi dukungan self-efficacy, rekomendasikan penguatan kepercayaan diri akademik.',
      conditions: ['INDIKASI_DUKUNGAN_SELF_EFFICACY'],
      conclusions: ['GOAL_DUKUNGAN_SELF_EFFICACY'],
      priorityOrder: 140,
    ),
    ExpertRule(
      code: 'R15',
      name: 'Rekomendasi Pemeliharaan Prestasi (Kondisi Baik)',
      description: 'Jika kondisi akademik baik, rekomendasikan pemeliharaan dan pengayaan akademik.',
      conditions: ['INDIKASI_KONDISI_BAIK'],
      conclusions: ['GOAL_PEMELIHARAAN_PRESTASI'],
      priorityOrder: 150,
    ),
    ExpertRule(
      code: 'R16',
      name: 'Rekomendasi Pemeliharaan (Konsultasi Berkala)',
      description: 'Jika kondisi akademik cukup stabil, rekomendasikan pemeliharaan dan konsultasi berkala.',
      conditions: ['INDIKASI_KONSULTASI_BERKALA'],
      conclusions: ['GOAL_PEMELIHARAAN_PRESTASI'],
      priorityOrder: 160,
    ),
  ];
}
