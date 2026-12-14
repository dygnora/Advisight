import '../entities/fc_models.dart';

/// Catalog of all symbolic facts (initial, derived, and goal) for
/// `DefaultKnowledgeBase.simulationDraft` v1.0, ported verbatim from AkademikFC.
///
/// Consultation-only facts (`KONSULTASI_*` for R17–R21) are intentionally omitted.
class FcFactCatalog {
  const FcFactCatalog._();

  static const List<Fact> v1Facts = [
    Fact(
      code: 'IPK_PERLU_PERHATIAN',
      name: 'IPK Perlu Perhatian (< 2.75)',
      description: 'IPK mahasiswa berada di bawah 2.75 (rentang perlu perhatian akademik).',
      type: FactType.initial,
      sourceVariable: 'gpa',
      evidenceNote: 'Mengacu batas bawah predikat Sangat Memuaskan SN-Dikti (2.75); status DRAFT simulasi.',
    ),
    Fact(
      code: 'IPK_CUKUP',
      name: 'IPK Cukup / Baik (2.75 – 3.50)',
      description: 'IPK mahasiswa berada pada rentang 2.75 sampai 3.50.',
      type: FactType.initial,
      sourceVariable: 'gpa',
      evidenceNote: 'Rentang Sangat Memuaskan SN-Dikti; status DRAFT simulasi.',
    ),
    Fact(
      code: 'IPK_TINGGI',
      name: 'IPK Tinggi (> 3.50)',
      description: 'IPK mahasiswa berada di atas 3.50.',
      type: FactType.initial,
      sourceVariable: 'gpa',
      evidenceNote: 'Rentang Pujian SN-Dikti; status DRAFT simulasi.',
    ),
    Fact(
      code: 'KEHADIRAN_DI_BAWAH_STANDAR',
      name: 'Kehadiran Di Bawah Standar (< 75%)',
      description: 'Rata-rata kehadiran 4 semester kurang dari 75%.',
      type: FactType.initial,
      sourceVariable: 'attendance',
      evidenceNote:
          'Batas minimal umum keikutsertaan UAS (75%); status DRAFT simulasi.',
    ),
    Fact(
      code: 'KEHADIRAN_MEMENUHI_STANDAR',
      name: 'Kehadiran Memenuhi Standar (>= 75%)',
      description: 'Rata-rata kehadiran 4 semester minimal 75%.',
      type: FactType.initial,
      sourceVariable: 'attendance',
      evidenceNote: 'Memenuhi batas minimal umum keikutsertaan UAS (75%); status DRAFT simulasi.',
    ),
    Fact(
      code: 'SE_RENDAH',
      name: 'Self-Efficacy Akademik Rendah (< 2.50)',
      description: 'Rata-rata skor adaptasi TIASS berada di bawah titik tengah skala 1–4 (2.50).',
      type: FactType.initial,
      sourceVariable: 'self_efficacy',
      evidenceNote: 'Titik tengah matematis skala Likert 1–4; definisi operasional DRAFT simulasi.',
    ),
    Fact(
      code: 'SE_SEDANG',
      name: 'Self-Efficacy Akademik Sedang (2.50 – 3.24)',
      description:
          'Rata-rata skor adaptasi TIASS berada pada rentang 2.50 sampai 3.24.',
      type: FactType.initial,
      sourceVariable: 'self_efficacy',
      evidenceNote: 'Definisi operasional skala Likert 1–4; DRAFT simulasi.',
    ),
    Fact(
      code: 'SE_TINGGI',
      name: 'Self-Efficacy Akademik Tinggi (>= 3.25)',
      description: 'Rata-rata skor adaptasi TIASS minimal 3.25.',
      type: FactType.initial,
      sourceVariable: 'self_efficacy',
      evidenceNote:
          'Kuartil atas skala Likert 1–4; definisi operasional DRAFT simulasi.',
    ),
    Fact(
      code: 'INDIKASI_EVALUASI_PRIORITAS',
      name: 'Indikasi Evaluasi Akademik Prioritas',
      description:
          'Kombinasi IPK perlu perhatian dan kehadiran di bawah standar.',
      type: FactType.derived,
    ),
    Fact(
      code: 'INDIKASI_PENDAMPINGAN_STRATEGI_STUDI',
      name: 'Indikasi Pendampingan Strategi Studi',
      description: 'IPK perlu perhatian meskipun kehadiran memenuhi standar.',
      type: FactType.derived,
    ),
    Fact(
      code: 'INDIKASI_PEMANTAUAN_KEHADIRAN',
      name: 'Indikasi Pemantauan Kehadiran',
      description: 'Kehadiran di bawah standar 75% pada mahasiswa ber-IPK cukup atau tinggi.',
      type: FactType.derived,
    ),
    Fact(
      code: 'INDIKASI_DUKUNGAN_SELF_EFFICACY',
      name: 'Indikasi Dukungan Self-Efficacy Akademik',
      description: 'Skor rata-rata kepercayaan diri akademik berada di bawah titik tengah skala.',
      type: FactType.derived,
    ),
    Fact(
      code: 'INDIKASI_KONDISI_BAIK',
      name: 'Indikasi Kondisi Akademik Baik',
      description: 'IPK, kehadiran, dan kepercayaan diri akademik berada pada kondisi baik.',
      type: FactType.derived,
    ),
    Fact(
      code: 'INDIKASI_KONSULTASI_BERKALA',
      name: 'Indikasi Konsultasi Akademik Berkala',
      description:
          'Kondisi akademik cukup stabil dan memerlukan pemantauan berkala.',
      type: FactType.derived,
    ),
    Fact(
      code: 'GOAL_KONSULTASI_TERPADU',
      name: 'Goal: Konsultasi Akademik Terpadu',
      description: 'Rekomendasi konsultasi terpadu bersama Dosen PA.',
      type: FactType.goal,
    ),
    Fact(
      code: 'GOAL_EVALUASI_AKADEMIK',
      name: 'Goal: Evaluasi Kinerja & Rencana Studi',
      description: 'Rekomendasi evaluasi kinerja akademik dan rencana studi.',
      type: FactType.goal,
    ),
    Fact(
      code: 'GOAL_PEMANTAUAN_KEHADIRAN',
      name: 'Goal: Pemantauan Kehadiran Perkuliahan',
      description:
          'Rekomendasi pemantauan kehadiran dan keterlibatan perkuliahan.',
      type: FactType.goal,
    ),
    Fact(
      code: 'GOAL_STRATEGI_BELAJAR',
      name: 'Goal: Pendampingan Strategi Belajar',
      description: 'Rekomendasi pendampingan strategi belajar akademik.',
      type: FactType.goal,
    ),
    Fact(
      code: 'GOAL_DUKUNGAN_SELF_EFFICACY',
      name: 'Goal: Penguatan Kepercayaan Diri Akademik',
      description: 'Rekomendasi dukungan penguatan academic self-efficacy.',
      type: FactType.goal,
    ),
    Fact(
      code: 'GOAL_PEMELIHARAAN_PRESTASI',
      name: 'Goal: Pemeliharaan & Pengayaan Akademik',
      description: 'Rekomendasi pemeliharaan capaian dan pengayaan akademik.',
      type: FactType.goal,
    ),
  ];
}
