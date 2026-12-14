import '../entities/fc_models.dart';

/// Translates technical [ForwardChainingResult] outputs (fact codes, fired rules,
/// and catalog recommendations) into natural, non-judgmental Indonesian
/// narratives framing outputs as academic indications and mentoring guidance
/// for Dosen PA without altering inference logic.
class RecommendationPresentationHelper {
  const RecommendationPresentationHelper._();

  /// Summarizes the overall academic condition identified by the initial facts
  /// in plain Indonesian without exposing raw internal fact codes.
  static String buildConditionSummary(ForwardChainingResult result) {
    if (result.status == InferenceStatus.incompleteData) {
      return 'Data akademik belum lengkap sehingga sistem belum dapat menyimpulkan kebutuhan pendampingan.';
    }
    if (result.status == InferenceStatus.noMatchingRule) {
      return 'Data akademik sudah lengkap, namun kombinasi kondisi saat ini belum tercakup pada aturan pendampingan yang tersedia. Disarankan konsultasi langsung dengan Dosen PA.';
    }
    if (result.status == InferenceStatus.inferenceError) {
      return 'Terjadi kendala teknis saat memproses data akademik. Silakan muat ulang atau hubungi pengelola sistem.';
    }

    final facts = result.initialFacts.toSet();
    final parts = <String>[];

    if (facts.contains('IPK_PERLU_PERHATIAN')) {
      parts.add(
        'capaian IPK berada pada rentang yang perlu perhatian (< 2,75)',
      );
    } else if (facts.contains('IPK_CUKUP')) {
      parts.add('capaian IPK berada pada kategori cukup/baik (2,75–3,50)');
    } else if (facts.contains('IPK_TINGGI')) {
      parts.add('capaian IPK berada pada kategori tinggi (> 3,50)');
    }

    if (facts.contains('KEHADIRAN_DI_BAWAH_STANDAR')) {
      parts.add('rata-rata kehadiran 4 semester di bawah standar umum 75%');
    } else if (facts.contains('KEHADIRAN_MEMENUHI_STANDAR')) {
      parts.add('rata-rata kehadiran memenuhi standar minimal 75%');
    }

    if (facts.contains('SE_RENDAH')) {
      parts.add(
        'skor Academic Self-Efficacy berada di bawah titik tengah skala (< 2,50)',
      );
    } else if (facts.contains('SE_SEDANG')) {
      parts.add('skor Academic Self-Efficacy berada pada tingkat sedang');
    } else if (facts.contains('SE_TINGGI')) {
      parts.add('skor Academic Self-Efficacy berada pada tingkat tinggi');
    }

    if (parts.isEmpty) {
      return 'Sistem telah mengevaluasi indikator akademik yang tersedia.';
    }

    final joined = parts.length == 1
        ? parts.first
        : '${parts.sublist(0, parts.length - 1).join(", ")}, serta ${parts.last}';
    return 'Berdasarkan data akademik yang tercatat, $joined. Kondisi ini menjadi dasar penentuan rekomendasi pendampingan akademik di bawah ini.';
  }

  /// Returns plain-Indonesian list of detected academic conditions.
  static List<String> buildPlainConditionBullets(ForwardChainingResult result) {
    final facts = result.initialFacts.toSet();
    final bullets = <String>[];

    if (facts.contains('IPK_PERLU_PERHATIAN')) {
      bullets.add('Indeks Prestasi Kumulatif (IPK) berada di bawah 2,75.');
    } else if (facts.contains('IPK_CUKUP')) {
      bullets.add(
        'Indeks Prestasi Kumulatif (IPK) berada pada rentang 2,75–3,50.',
      );
    } else if (facts.contains('IPK_TINGGI')) {
      bullets.add('Indeks Prestasi Kumulatif (IPK) berada di atas 3,50.');
    }

    if (facts.contains('KEHADIRAN_DI_BAWAH_STANDAR')) {
      bullets.add('Rata-rata kehadiran 4 semester berada di bawah 75%.');
    } else if (facts.contains('KEHADIRAN_MEMENUHI_STANDAR')) {
      bullets.add(
        'Rata-rata kehadiran 4 semester memenuhi standar minimal (≥ 75%).',
      );
    }

    if (facts.contains('SE_RENDAH')) {
      bullets.add(
        'Kepercayaan diri dalam menjalani tugas akademik (Self-Efficacy) perlu penguatan (< 2,50).',
      );
    } else if (facts.contains('SE_SEDANG')) {
      bullets.add(
        'Kepercayaan diri akademik (Self-Efficacy) berada pada tingkat cukup/sedang.',
      );
    } else if (facts.contains('SE_TINGGI')) {
      bullets.add(
        'Kepercayaan diri akademik (Self-Efficacy) berada pada tingkat baik/tinggi.',
      );
    }

    return List.unmodifiable(bullets);
  }

  /// Provides structured PA-facing and reference student guidance grounded
  /// strictly in the active v1.0 recommendation code and triggered facts.
  static RecommendationGuidance guidanceFor(ResolvedRecommendation resolved) {
    final rec = resolved.recommendation;
    switch (rec.code) {
      case 'REC_KONSULTASI_TERPADU':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena kombinasi IPK yang perlu perhatian (< 2,75), kehadiran di bawah standar (< 75%), dan skor Self-Efficacy rendah (< 2,50) terdeteksi secara bersamaan.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Siapkan daftar mata kuliah yang dirasa paling menantang sebelum menemui Dosen PA.',
            'Sampaikan kendala perkuliahan atau jadwal secara terbuka saat sesi bimbingan.',
          ],
        );
      case 'REC_EVALUASI_AKADEMIK':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena capaian IPK berada di bawah 2,75 sehingga diperlukan peninjauan capaian mata kuliah dan strategi perbaikan nilai.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Periksa kembali transkrip nilai semester 1–4 dan catat mata kuliah dalam paket yang perlu diperbaiki.',
            'Diskusikan prioritas perbaikan atau pengulangan nilai bersama Dosen PA.',
          ],
        );
      case 'REC_PEMANTAUAN_KEHADIRAN':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena rata-rata kehadiran 4 semester berada di bawah batas umum 75%, yang berisiko memengaruhi keikutsertaan evaluasi perkuliahan.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Pantau rekap presensi pada tiap mata kuliah sejak awal semester.',
            'Komunikasikan sejak dini kepada dosen pengampu atau Dosen PA bila mengalami kendala kehadiran.',
          ],
        );
      case 'REC_STRATEGI_BELAJAR':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena kehadiran perkuliahan sudah memenuhi standar (≥ 75%), namun capaian IPK masih di bawah 2,75 sehingga fokus pendampingan diarahkan pada efektivitas belajar.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Evaluasi cara mencatat, mengulang materi, dan persiapan kuis/ujian.',
            'Manfaatkan asistensi, tutor sebaya, atau diskusi kelompok untuk materi yang sulit.',
          ],
        );
      case 'REC_DUKUNGAN_SELF_EFFICACY':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena skor rata-rata Academic Self-Efficacy berada di bawah titik tengah skala (< 2,50), sehingga penguatan keyakinan diri akademik dapat membantu proses studi.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Pecah target tugas besar menjadi langkah kecil yang lebih mudah diselesaikan.',
            'Jangan ragu bertanya atau berkonsultasi secara berkala dengan Dosen PA maupun dosen mata kuliah.',
          ],
        );
      case 'REC_PEMELIHARAAN_PRESTASI':
        return RecommendationGuidance(
          whyAppears: 'Muncul karena indikator IPK, kehadiran, dan Self-Efficacy berada pada kondisi baik atau stabil.',
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Pertahankan konsistensi kehadiran dan strategi belajar yang sudah berjalan baik.',
            'Pertimbangkan peluang pengayaan seperti asisten praktikum, riset dosen, atau kegiatan akademik.',
          ],
        );
      default:
        return RecommendationGuidance(
          whyAppears: rec.description,
          advisorSteps: rec.actionSteps,
          studentSteps: const [
            'Diskusikan hasil rekomendasi ini bersama Dosen PA pada sesi bimbingan terjadwal.',
          ],
        );
    }
  }
}
