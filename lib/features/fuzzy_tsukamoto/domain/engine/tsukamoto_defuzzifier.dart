import '../entities/fuzzy_models.dart';

/// Result of weighted-average Tsukamoto defuzzification.
class DefuzzificationResult {
  const DefuzzificationResult({
    required this.status,
    required this.sumAlpha,
    required this.sumAlphaZ,
    required this.finalScore,
    required this.priorityCategory,
  });

  final TsukamotoStatus status;
  final double sumAlpha;
  final double sumAlphaZ;
  final double? finalScore;
  final PriorityCategory? priorityCategory;
}

/// Computes weighted-average crisp output Z* = sum(alpha_i * z_i) / sum(alpha_i)
/// and classifies priority category using [OutputThresholds].
class TsukamotoDefuzzifier {
  const TsukamotoDefuzzifier();

  DefuzzificationResult defuzzify({
    required double sumAlpha,
    required double sumAlphaZ,
    OutputThresholds? outputThresholds,
  }) {
    if (sumAlpha <= 0.0 || sumAlpha.isNaN || sumAlpha.isInfinite) {
      return const DefuzzificationResult(
        status: TsukamotoStatus.noActiveRules,
        sumAlpha: 0.0,
        sumAlphaZ: 0.0,
        finalScore: null,
        priorityCategory: null,
      );
    }

    final zStar = sumAlphaZ / sumAlpha;
    final category = outputThresholds?.classify(zStar);

    return DefuzzificationResult(
      status: TsukamotoStatus.success,
      sumAlpha: sumAlpha,
      sumAlphaZ: sumAlphaZ,
      finalScore: zStar,
      priorityCategory: category,
    );
  }
}
