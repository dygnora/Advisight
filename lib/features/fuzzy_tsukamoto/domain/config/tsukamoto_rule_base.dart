import '../entities/fuzzy_models.dart';

/// Complete 27-rule (3 × 3 × 3) Fuzzy Tsukamoto rule base matching AkademikFT.
///
/// Order and composite risk point mapping are preserved identically:
/// - `Rendah` = 2 risk points
/// - `Sedang` = 1 risk point
/// - `Tinggi` = 0 risk points
/// - Total risk >= 3 -> [OutputConsequent.highPriority], else [OutputConsequent.lowPriority].
class TsukamotoRuleBase {
  const TsukamotoRuleBase._();

  static List<TsukamotoRule> buildDefault27Rules() {
    final rules = <TsukamotoRule>[];
    var number = 1;
    for (final gpa in FuzzyLevel.values) {
      for (final att in FuzzyLevel.values) {
        for (final eff in FuzzyLevel.values) {
          final riskScore =
              _riskPoints(gpa) + _riskPoints(att) + _riskPoints(eff);
          final consequent = riskScore >= 3
              ? OutputConsequent.highPriority
              : OutputConsequent.lowPriority;
          rules.add(
            TsukamotoRule(
              ruleNumber: number++,
              gpaLevel: gpa,
              attendanceLevel: att,
              selfEfficacyLevel: eff,
              consequent: consequent,
              rationale: 'Skor risiko komposit = $riskScore/6',
            ),
          );
        }
      }
    }
    return List.unmodifiable(rules);
  }

  static int _riskPoints(FuzzyLevel level) {
    return switch (level) {
      FuzzyLevel.low => 2,
      FuzzyLevel.medium => 1,
      FuzzyLevel.high => 0,
    };
  }
}
