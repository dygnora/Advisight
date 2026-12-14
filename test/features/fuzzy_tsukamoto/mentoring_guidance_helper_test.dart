import 'package:advisight/features/fuzzy_tsukamoto/domain/engine/tsukamoto_engine.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/services/mentoring_guidance_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = TsukamotoEngine();

  test('distinguishes deep-low (0-15) from border-low (15-35) guidance', () {
    final deepLow = engine.evaluate(
      const FuzzyInput(gpa: 3.90, attendance: 98.0, selfEfficacy: 3.90),
    );
    final borderLow = engine.evaluate(
      const FuzzyInput(gpa: 3.84, attendance: 97.5, selfEfficacy: 3.13),
    );

    final gDeep = MentoringGuidanceHelper.build(deepLow);
    final gBorder = MentoringGuidanceHelper.build(borderLow);

    expect(gDeep.subBandLabel, contains('0–15'));
    expect(gBorder.subBandLabel, contains('15–35'));
    expect(
      gDeep.followUpSuggestions.first,
      isNot(gBorder.followUpSuggestions.first),
    );
  });

  test(
    'distinguishes urgent-high (65-82) from intensive-high (82-100) guidance',
    () {
      final intensiveHigh = engine.evaluate(
        const FuzzyInput(gpa: 1.50, attendance: 45.0, selfEfficacy: 1.25),
      );
      final urgentHigh = engine.evaluate(
        const FuzzyInput(gpa: 2.20, attendance: 60.0, selfEfficacy: 2.20),
      );

      final gIntensive = MentoringGuidanceHelper.build(intensiveHigh);
      final gUrgent = MentoringGuidanceHelper.build(
        urgentHigh,
        dimensionScores: const {
          'Interaksi Lingkungan Kampus': 3.2,
          'Keseimbangan Kuliah & Pribadi': 2.2,
        },
      );

      expect(gIntensive.subBandLabel, contains('82–100'));
      expect(gUrgent.subBandLabel, contains('65–82'));
      expect(
        gUrgent.contributingFactors.any(
          (f) => f.contains('Keseimbangan Kuliah & Pribadi'),
        ),
        isTrue,
      );
      expect(
        gIntensive.followUpSuggestions.first,
        isNot(gUrgent.followUpSuggestions.first),
      );
    },
  );
}
