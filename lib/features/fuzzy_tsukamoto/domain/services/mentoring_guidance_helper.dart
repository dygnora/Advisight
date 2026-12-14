import '../entities/fuzzy_models.dart';

/// Translates [TsukamotoResult] into structured, non-judgmental Indonesian
/// interpretation and PA follow-up guidance matching AkademikFT.
class MentoringGuidanceHelper {
  const MentoringGuidanceHelper._();

  static MentoringGuidance build(
    TsukamotoResult result, {
    Map<String, double> dimensionScores = const {},
    bool isStudentAudience = false,
  }) {
    final score = result.finalScore ?? 0.0;
    final gpa = result.input.gpa;
    final att = result.input.attendance;
    final eff = result.input.selfEfficacy;

    final gpaLevel = _dominantLevel(result.gpaMembership);
    final attLevel = _dominantLevel(result.attendanceMembership);
    final effLevel = _dominantLevel(result.selfEfficacyMembership);

    final factors = <String>[
      'IPK (${gpa.toStringAsFixed(2)}): berada pada kategori ${gpaLevel.label}.',
      'Kehadiran (${att.toStringAsFixed(1)}%): berada pada kategori ${attLevel.label}.',
      'Keyakinan Diri Belajar (${eff.toStringAsFixed(2)}): berada pada kategori ${effLevel.label}.',
    ];

    String? lowestDimension;
    double? lowestDimScore;
    if (dimensionScores.isNotEmpty) {
      for (final entry in dimensionScores.entries) {
        if (lowestDimScore == null || entry.value < lowestDimScore) {
          lowestDimScore = entry.value;
          lowestDimension = entry.key;
        }
      }
      if (lowestDimension != null &&
          lowestDimScore != null &&
          lowestDimScore < 3.0) {
        factors.add(
          'Aspek kuesioner terendah ada pada "$lowestDimension" (${lowestDimScore.toStringAsFixed(2)}).',
        );
      }
    }

    final band = _classifySubBand(score);
    final attentionAreas = _collectAttentionAreas(gpaLevel, attLevel, effLevel);
    final interpretation = _buildInterpretation(
      band: band,
      score: score,
      attentionAreas: attentionAreas,
      gpa: gpa,
      att: att,
      eff: eff,
      isStudentAudience: isStudentAudience,
    );

    final suggestions = _buildFollowUpSuggestions(
      band: band,
      gpa: gpa,
      att: att,
      eff: eff,
      gpaLevel: gpaLevel,
      attLevel: attLevel,
      effLevel: effLevel,
      lowestDimension: lowestDimension,
      isStudentAudience: isStudentAudience,
    );

    final literature = _buildLiteratureBasis(
      effLevel: effLevel,
      attLevel: attLevel,
    );

    return MentoringGuidance(
      subBandLabel: band.label,
      urgencyFrame: band.urgencyFrame,
      headline: band.headline,
      interpretation: interpretation,
      contributingFactors: List.unmodifiable(factors),
      followUpSuggestions: List.unmodifiable(suggestions),
      literatureBasis: List.unmodifiable(literature),
    );
  }

  static _ScoreSubBand _classifySubBand(double score) {
    if (score <= 15.0) {
      return const _ScoreSubBand(
        tier: _Tier.lowDeep,
        label: 'Sangat Stabil (0–15)',
        urgencyFrame: 'Pemantauan Rutin & Pengayaan',
        headline: 'Kondisi Akademik Sangat Stabil',
      );
    }
    if (score <= 35.0) {
      return const _ScoreSubBand(
        tier: _Tier.lowBorder,
        label: 'Stabil dengan Catatan Ringan (15–35)',
        urgencyFrame: 'Check-in Preventif',
        headline: 'Kondisi Baik dengan Ruang Penguatan Ringan',
      );
    }
    if (score <= 50.0) {
      return const _ScoreSubBand(
        tier: _Tier.mediumEarly,
        label: 'Transisi Awal (35–50)',
        urgencyFrame: 'Bimbingan Terarah',
        headline: 'Perlu Pemantauan Terarah',
      );
    }
    if (score <= 65.0) {
      return const _ScoreSubBand(
        tier: _Tier.mediumActive,
        label: 'Perlu Perhatian Aktif (50–65)',
        urgencyFrame: 'Rencana Belajar Terukur',
        headline: 'Perlu Perhatian Aktif Berkala',
      );
    }
    if (score <= 82.0) {
      return const _ScoreSubBand(
        tier: _Tier.highUrgent,
        label: 'Prioritas Segera (65–82)',
        urgencyFrame: 'Konsultasi Proaktif PA',
        headline: 'Perlu Pendampingan Prioritas Segera',
      );
    }
    return const _ScoreSubBand(
      tier: _Tier.highIntensive,
      label: 'Prioritas Intensif (82–100)',
      urgencyFrame: 'Pendampingan Intensif Berkala',
      headline: 'Perlu Pendampingan Intensif',
    );
  }

  static List<String> _collectAttentionAreas(
    FuzzyLevel gpaLevel,
    FuzzyLevel attLevel,
    FuzzyLevel effLevel,
  ) {
    final areas = <String>[];
    if (gpaLevel == FuzzyLevel.low) {
      areas.add('capaian IPK');
    } else if (gpaLevel == FuzzyLevel.medium) {
      areas.add('kestabilan IPK');
    }
    if (attLevel == FuzzyLevel.low) {
      areas.add('tingkat kehadiran');
    } else if (attLevel == FuzzyLevel.medium) {
      areas.add('konsistensi kehadiran');
    }
    if (effLevel == FuzzyLevel.low) {
      areas.add('keyakinan diri belajar');
    } else if (effLevel == FuzzyLevel.medium) {
      areas.add('penguatan keyakinan diri belajar');
    }
    return areas;
  }

  static String _buildInterpretation({
    required _ScoreSubBand band,
    required double score,
    required List<String> attentionAreas,
    required double gpa,
    required double att,
    required double eff,
    required bool isStudentAudience,
  }) {
    final areasText = attentionAreas.join(', ');
    final scoreText = score.toStringAsFixed(2);

    if (isStudentAudience) {
      return switch (band.tier) {
        _Tier.lowDeep =>
          'Dengan skor $scoreText, capaian IPK (${gpa.toStringAsFixed(2)}), kehadiran (${att.toStringAsFixed(1)}%), dan keyakinan diri belajar Anda (${eff.toStringAsFixed(2)}) berada dalam kondisi sangat baik.',
        _Tier.lowBorder =>
          attentionAreas.isNotEmpty
              ? 'Skor Anda ($scoreText) masih termasuk prioritas rendah, namun ada bagian yang mulai perlu dijaga pada $areasText agar tidak menurun di semester berikutnya.'
              : 'Skor Anda ($scoreText) berada pada prioritas rendah dengan kondisi belajar yang cukup stabil.',
        _Tier.mediumEarly =>
          'Skor Anda ($scoreText) mulai memasuki kategori sedang${attentionAreas.isNotEmpty ? ', terutama pada $areasText' : ''}. Ini waktu yang tepat untuk berdiskusi ringan dengan dosen PA sebelum kendala berkembang.',
        _Tier.mediumActive =>
          'Skor Anda ($scoreText) menunjukkan bahwa Anda perlu memperhatikan $areasText secara lebih aktif agar perkembangan studi tetap terjaga.',
        _Tier.highUrgent =>
          'Hasil evaluasi (skor $scoreText) menunjukkan bahwa Anda perlu mendapatkan perhatian dan pendampingan lebih lanjut dari dosen PA${attentionAreas.isNotEmpty ? ', terutama terkait $areasText' : ''}.',
        _Tier.highIntensive =>
          'Hasil evaluasi (skor $scoreText) menunjukkan bahwa Anda sangat disarankan mengikuti pendampingan akademik secara lebih rutin bersama dosen PA${attentionAreas.isNotEmpty ? ' terkait $areasText' : ''}.',
      };
    }

    return switch (band.tier) {
      _Tier.lowDeep =>
        'Dengan skor $scoreText, IPK (${gpa.toStringAsFixed(2)}), kehadiran (${att.toStringAsFixed(1)}%), dan keyakinan diri belajar mahasiswa (${eff.toStringAsFixed(2)}) berada dalam kondisi sangat baik.',
      _Tier.lowBorder =>
        attentionAreas.isNotEmpty
            ? 'Skor $scoreText masih berada pada prioritas rendah, namun mulai menyentuh area transisi pada $areasText. Obrolan singkat saat bimbingan rutin dapat membantu menjaga konsistensinya.'
            : 'Skor $scoreText berada pada prioritas rendah dengan kondisi akademik yang relatif stabil.',
      _Tier.mediumEarly =>
        'Skor $scoreText menunjukkan kondisi mulai masuk ke prioritas sedang${attentionAreas.isNotEmpty ? ', terutama pada $areasText' : ''}. Bimbingan ringan lebih awal dapat membantu mahasiswa tetap berada di jalur yang baik.',
      _Tier.mediumActive =>
        'Skor $scoreText berada di paruh atas kategori sedang${attentionAreas.isNotEmpty ? ' karena $areasText masih perlu diperkuat' : ''}. Mahasiswa disarankan menyusun target belajar yang jelas bersama dosen PA.',
      _Tier.highUrgent =>
        'Skor $scoreText menunjukkan mahasiswa perlu mendapatkan perhatian dan pendampingan lebih lanjut dari dosen PA${attentionAreas.isNotEmpty ? ', terutama terkait $areasText' : ''}.',
      _Tier.highIntensive =>
        'Skor $scoreText berada pada prioritas tertinggi${attentionAreas.isNotEmpty ? ' karena kombinasi $areasText' : ''}. Mahasiswa disarankan mengikuti pendampingan secara lebih rutin bersama dosen PA.',
    };
  }

  static List<String> _buildFollowUpSuggestions({
    required _ScoreSubBand band,
    required double gpa,
    required double att,
    required double eff,
    required FuzzyLevel gpaLevel,
    required FuzzyLevel attLevel,
    required FuzzyLevel effLevel,
    required String? lowestDimension,
    required bool isStudentAudience,
  }) {
    final list = <String>[];

    if (isStudentAudience) {
      switch (band.tier) {
        case _Tier.lowDeep:
          list.add(
            'Pertahankan ritme belajar Anda saat ini, dan pertimbangkan mengikuti kegiatan pengembangan diri seperti asisten praktikum atau kompetisi akademik.',
          );
        case _Tier.lowBorder:
          list.add(
            'Tetap ikuti jadwal bimbingan rutin bersama dosen PA dan jaga konsistensi belajar pada mata kuliah semester ini.',
          );
        case _Tier.mediumEarly:
          list.add(
            'Jadwalkan diskusi ringan dengan dosen PA untuk memetakan mata kuliah yang dirasa cukup menantang.',
          );
        case _Tier.mediumActive:
          list.add(
            'Buat target belajar mingguan yang lebih terarah bersama dosen PA dan manfaatkan belajar kelompok dengan teman.',
          );
        case _Tier.highUrgent:
          list.add(
            'Segera hubungi dosen PA Anda untuk berdiskusi mengenai kendala akademik yang sedang dihadapi agar dapat menemukan solusi yang tepat.',
          );
        case _Tier.highIntensive:
          list.add(
            'Anda disarankan untuk mengikuti pendampingan akademik secara lebih rutin bersama dosen PA (misalnya tiap 2–3 minggu) agar progres belajar terpantau.',
          );
      }

      if (gpa < 2.50) {
        list.add(
          'Coba tinjau kembali hasil belajar Anda, identifikasi mata kuliah yang masih perlu ditingkatkan, dan manfaatkan jam konsultasi dosen pengampu.',
        );
      } else if (gpaLevel == FuzzyLevel.medium) {
        list.add(
          'Atur kembali jadwal belajar agar waktu belajar pada mata kuliah inti menjadi lebih terarah.',
        );
      }

      if (att < 75.0) {
        list.add(
          'Usahakan untuk lebih konsisten menghadiri setiap perkuliahan agar tidak terkendala syarat ujian, dan sampaikan ke dosen PA jika ada kendala jadwal atau kesehatan.',
        );
      } else if (att < 85.0 && attLevel != FuzzyLevel.high) {
        list.add(
          'Jaga kehadiran Anda tetap di atas 80% agar tetap aman mengikuti seluruh evaluasi perkuliahan.',
        );
      }

      if (effLevel == FuzzyLevel.low || eff < 2.50) {
        list.add(
          'Coba bagi tugas yang terasa berat menjadi langkah kecil yang lebih mudah diselesaikan, dan jangan ragu berdiskusi dengan teman atau kakak tingkat.',
        );
      } else if (effLevel == FuzzyLevel.medium) {
        list.add(
          'Terus bangun kebiasaan bertanya saat kelas atau berdiskusi dengan dosen agar rasa percaya diri dalam belajar semakin kuat.',
        );
      }

      return list;
    }

    switch (band.tier) {
      case _Tier.lowDeep:
        list.add(
          'Apresiasi capaian mahasiswa saat perwalian rutin dan dorong untuk mengikuti pengayaan seperti asisten praktikum atau riset.',
        );
      case _Tier.lowBorder:
        list.add(
          'Lakukan obrolan singkat saat pertemuan rutin untuk memastikan mahasiswa tetap nyaman mengikuti perkuliahan semester ini.',
        );
      case _Tier.mediumEarly:
        list.add(
          'Jadwalkan diskusi singkat 1-on-1 untuk memetakan mata kuliah yang dirasa menantang dan membantu mahasiswa menyusun jadwal belajar.',
        );
      case _Tier.mediumActive:
        list.add(
          'Ajak mahasiswa menyusun target perbaikan nilai dan kehadiran yang realistis, serta sarankan belajar bersama teman atau tutor sebaya.',
        );
      case _Tier.highUrgent:
        list.add(
          'Hubungi mahasiswa secara proaktif untuk konsultasi tatap muka guna membahas kendala studi yang sedang dihadapi.',
        );
      case _Tier.highIntensive:
        list.add(
          'Jadwalkan pendampingan rutin (tiap 2–3 minggu) dan koordinasikan dengan kaprodi atau layanan kampus terkait jika ada kendala non-akademik.',
        );
    }

    if (gpa < 2.50) {
      list.add(
        'Bantu mahasiswa meninjau kembali mata kuliah yang nilainya masih rendah dan arahkan untuk memanfaatkan jam konsultasi dosen pengampu.',
      );
    } else if (gpaLevel == FuzzyLevel.medium) {
      list.add(
        'Diskusikan cara mengatur jadwal belajar agar capaian pada mata kuliah inti bisa meningkat lebih stabil.',
      );
    }

    if (att < 75.0) {
      list.add(
        'Tanyakan kendala di balik ketidakhadiran (< 75% berisiko pada syarat ujian), seperti masalah jadwal, transportasi, atau kesehatan.',
      );
    } else if (att < 85.0 && attLevel != FuzzyLevel.high) {
      list.add(
        'Ingatkan mahasiswa untuk menjaga kehadiran tetap konsisten di atas 80% menjelang ujian akhir.',
      );
    }

    if (effLevel == FuzzyLevel.low || eff < 2.50) {
      list.add(
        'Bantu mahasiswa memecah target tugas menjadi langkah kecil agar lebih percaya diri dalam belajar, serta hubungkan dengan mentor sebaya bila tersedia.',
      );
    } else if (effLevel == FuzzyLevel.medium) {
      list.add(
        'Berikan umpan balik positif atas progres yang sudah baik untuk menjaga semangat dan rasa percaya diri mahasiswa.',
      );
    }

    if (lowestDimension != null && eff < 3.0) {
      list.add(
        'Fokuskan percakapan pada aspek "$lowestDimension" karena skornya paling rendah dibanding dimensi lainnya.',
      );
    }

    return list;
  }

  static List<String> _buildLiteratureBasis({
    required FuzzyLevel effLevel,
    required FuzzyLevel attLevel,
  }) {
    final refs = <String>[
      'Model Intervensi Bertingkat / Early Warning System (MTSS/EWS & NACADA): membedakan dukungan preventif (Tier 1), bimbingan terarah (Tier 2), hingga pendampingan intensif (Tier 3).',
    ];
    if (effLevel != FuzzyLevel.high) {
      refs.add(
        'Social Cognitive Theory (Bandura) & TIASS (Darmayanti et al., 2024): efikasi diri akademik memengaruhi ketekunan belajar dan dapat ditingkatkan lewat pengalaman keberhasilan bertahap serta umpan balik konstruktif.',
      );
    }
    if (attLevel != FuzzyLevel.high) {
      refs.add(
        'Literatur Kehadiran & Retensi Mahasiswa: penurunan kehadiran merupakan indikator dini keterlibatan belajar sebelum nilai akhir semester turun.',
      );
    }
    return refs;
  }

  static FuzzyLevel _dominantLevel(VariableMembership m) {
    if (m.low >= m.medium && m.low >= m.high) return FuzzyLevel.low;
    if (m.medium >= m.low && m.medium >= m.high) return FuzzyLevel.medium;
    return FuzzyLevel.high;
  }
}

enum _Tier {
  lowDeep,
  lowBorder,
  mediumEarly,
  mediumActive,
  highUrgent,
  highIntensive,
}

class _ScoreSubBand {
  const _ScoreSubBand({
    required this.tier,
    required this.label,
    required this.urgencyFrame,
    required this.headline,
  });

  final _Tier tier;
  final String label;
  final String urgencyFrame;
  final String headline;
}
