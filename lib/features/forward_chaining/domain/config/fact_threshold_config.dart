import '../entities/fc_models.dart';

/// Centralized, versioned threshold configuration for converting validated
/// numerical academic indicators into initial symbolic facts.
///
/// Ported verbatim from AkademikFC (`FactThresholdConfig.simulationDraft`).
class FactThresholdConfig {
  const FactThresholdConfig({
    this.gpaAttentionMaxExclusive = 2.75,
    this.gpaModerateMaxInclusive = 3.50,
    this.attendanceStandardMinInclusive = 75.0,
    this.selfEfficacyLowMaxExclusive = 2.50,
    this.selfEfficacyModerateMaxExclusive = 3.25,
  });

  /// SN-Dikti: < 2.75 falls below the "Sangat Memuaskan" lower bound (2.76).
  final double gpaAttentionMaxExclusive;

  /// SN-Dikti: 2.75–3.50 ("Sangat Memuaskan"), > 3.50 ("Pujian").
  final double gpaModerateMaxInclusive;

  /// Common Indonesian university minimum attendance threshold for UAS (75%).
  final double attendanceStandardMinInclusive;

  /// Mathematical midpoint of the 1–4 Likert scale: (1 + 4) / 2 = 2.50.
  final double selfEfficacyLowMaxExclusive;

  /// Upper quartile boundary of the 1–4 Likert scale: 3.25.
  final double selfEfficacyModerateMaxExclusive;

  static const FactThresholdConfig simulationDraft = FactThresholdConfig();
}

/// Converts validated [AcademicInput] into initial symbolic facts.
class FactExtractor {
  const FactExtractor({this.thresholds = FactThresholdConfig.simulationDraft});

  final FactThresholdConfig thresholds;

  List<String> extractInitialFacts(AcademicInput input) {
    if (!input.gpa.isFinite ||
        input.gpa < 0.0 ||
        input.gpa > 4.0 ||
        !input.attendance.isFinite ||
        input.attendance < 0.0 ||
        input.attendance > 100.0 ||
        !input.selfEfficacy.isFinite ||
        input.selfEfficacy < 1.0 ||
        input.selfEfficacy > 4.0) {
      throw ArgumentError(
        'Input akademik di luar domain valid (IPK 0–4, Kehadiran 0–100, Self-Efficacy 1–4).',
      );
    }

    final facts = <String>[];

    // 1. GPA / IPK fact
    if (input.gpa < thresholds.gpaAttentionMaxExclusive) {
      facts.add('IPK_PERLU_PERHATIAN');
    } else if (input.gpa <= thresholds.gpaModerateMaxInclusive) {
      facts.add('IPK_CUKUP');
    } else {
      facts.add('IPK_TINGGI');
    }

    // 2. Attendance fact (2-tier threshold based on 75% standard)
    if (input.attendance < thresholds.attendanceStandardMinInclusive) {
      facts.add('KEHADIRAN_DI_BAWAH_STANDAR');
    } else {
      facts.add('KEHADIRAN_MEMENUHI_STANDAR');
    }

    // 3. Academic Self-Efficacy Total fact (1–4 effective mean)
    if (input.selfEfficacy < thresholds.selfEfficacyLowMaxExclusive) {
      facts.add('SE_RENDAH');
    } else if (input.selfEfficacy <
        thresholds.selfEfficacyModerateMaxExclusive) {
      facts.add('SE_SEDANG');
    } else {
      facts.add('SE_TINGGI');
    }

    return List.unmodifiable(facts);
  }
}
