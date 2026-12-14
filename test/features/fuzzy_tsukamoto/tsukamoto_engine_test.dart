import 'dart:convert';
import 'dart:io';

import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/engine/tsukamoto_engine.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/functions/membership_function.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const double tol = 1e-12;

  group('MembershipFunction', () {
    test(
      'LeftShoulderMF evaluates flat, slope, and zero regions accurately',
      () {
        const mf = LeftShoulderMF(flatEnd: 2.25, zeroStart: 2.75);
        expect(mf.evaluate(0.0), 1.0);
        expect(mf.evaluate(2.25), 1.0);
        expect(mf.evaluate(2.50), closeTo(0.5, tol));
        expect(mf.evaluate(2.75), 0.0);
        expect(mf.evaluate(4.0), 0.0);
      },
    );

    test(
      'RightShoulderMF evaluates zero, slope, and flat regions accurately',
      () {
        const mf = RightShoulderMF(zeroEnd: 80.0, flatStart: 92.0);
        expect(mf.evaluate(0.0), 0.0);
        expect(mf.evaluate(80.0), 0.0);
        expect(mf.evaluate(86.0), closeTo(0.5, tol));
        expect(mf.evaluate(92.0), 1.0);
        expect(mf.evaluate(100.0), 1.0);
      },
    );

    test('TriangularMF evaluates left, peak, right, and outside regions', () {
      const mf = TriangularMF(left: 2.25, peak: 3.00, right: 3.50);
      expect(mf.evaluate(2.25), 0.0);
      expect(mf.evaluate(2.625), closeTo(0.5, tol));
      expect(mf.evaluate(3.00), 1.0);
      expect(mf.evaluate(3.25), closeTo(0.5, tol));
      expect(mf.evaluate(3.50), 0.0);
      expect(mf.evaluate(4.00), 0.0);
    });

    test('TrapezoidalMF evaluates plateau and slopes accurately', () {
      const mf = TrapezoidalMF(
        left: 1.0,
        flatStart: 2.0,
        flatEnd: 3.0,
        right: 4.0,
      );
      expect(mf.evaluate(1.0), 0.0);
      expect(mf.evaluate(1.5), closeTo(0.5, tol));
      expect(mf.evaluate(2.0), 1.0);
      expect(mf.evaluate(2.5), 1.0);
      expect(mf.evaluate(3.0), 1.0);
      expect(mf.evaluate(3.5), closeTo(0.5, tol));
      expect(mf.evaluate(4.0), 0.0);
    });
  });

  group('MonotonicConsequentMF', () {
    test('MonotonicDecreasingMF inverts alpha to crisp z_i', () {
      const mf = MonotonicDecreasingMF(minDomain: 0.0, maxDomain: 100.0);
      expect(mf.invert(0.0), 100.0);
      expect(mf.invert(0.25), 75.0);
      expect(mf.invert(0.5), 50.0);
      expect(mf.invert(1.0), 0.0);
    });

    test('MonotonicIncreasingMF inverts alpha to crisp z_i', () {
      const mf = MonotonicIncreasingMF(minDomain: 0.0, maxDomain: 100.0);
      expect(mf.invert(0.0), 0.0);
      expect(mf.invert(0.25), 25.0);
      expect(mf.invert(0.5), 50.0);
      expect(mf.invert(1.0), 100.0);
    });
  });

  group('TsukamotoEngine & AkademikFT Golden Regression', () {
    const engine = TsukamotoEngine();
    final goldenJson = jsonDecode(
      File('test/fixtures/akademikft_golden.json').readAsStringSync(),
    ) as Map<String, dynamic>;

    test('all 27 rules match AkademikFT ruleNumber, antecedents, and consequent', () {
      final goldenRules = goldenJson['rules'] as List<dynamic>;
      final advisightRules = TsukamotoConfig.simulationDraft.rules;

      expect(advisightRules.length, 27);
      expect(goldenRules.length, 27);

      final seenKeys = <String>{};
      for (var i = 0; i < 27; i++) {
        final g = goldenRules[i] as Map<String, dynamic>;
        final r = advisightRules[i];
        expect(r.ruleNumber, g['n']);
        expect(r.gpaLevel.name, g['gpa']);
        expect(r.attendanceLevel.name, g['att']);
        expect(r.selfEfficacyLevel.name, g['se']);
        expect(r.consequent.name, g['cons']);
        seenKeys.add(
          '${r.gpaLevel.name}-${r.attendanceLevel.name}-${r.selfEfficacyLevel.name}',
        );
      }
      expect(seenKeys.length, 27);
    });

    test(
      'every one of the 27 rules can be activated individually at alpha = 1.0',
      () {
        const gpaPure = {
          FuzzyLevel.low: 1.50,
          FuzzyLevel.medium: 2.95,
          FuzzyLevel.high: 3.80,
        };
        const attPure = {
          FuzzyLevel.low: 50.0,
          FuzzyLevel.medium: 77.5,
          FuzzyLevel.high: 96.0,
        };
        const effPure = {
          FuzzyLevel.low: 1.50,
          FuzzyLevel.medium: 2.75,
          FuzzyLevel.high: 3.80,
        };

        final activatedRuleNumbers = <int>{};
        for (final rule in TsukamotoConfig.simulationDraft.rules) {
          final result = engine.evaluate(
            FuzzyInput(
              gpa: gpaPure[rule.gpaLevel]!,
              attendance: attPure[rule.attendanceLevel]!,
              selfEfficacy: effPure[rule.selfEfficacyLevel]!,
            ),
          );
          expect(result.status, TsukamotoStatus.success);
          expect(result.activeRules.length, 1);
          final active = result.activeRules.first;
          expect(active.rule.ruleNumber, rule.ruleNumber);
          expect(active.alphaPredicate, closeTo(1.0, tol));
          final expectedZ = rule.consequent == OutputConsequent.highPriority
              ? 100.0
              : 0.0;
          expect(active.crispZ, closeTo(expectedZ, tol));
          expect(result.finalScore, closeTo(expectedZ, tol));
          activatedRuleNumbers.add(rule.ruleNumber);
        }

        expect(activatedRuleNumbers.length, 27);
      },
    );

    test('matches AkademikFT golden intermediate and final outputs across all 56 vectors (tol = 1e-12)', () {
      final cases = goldenJson['cases'] as Map<String, dynamic>;
      expect(cases.length, 56);

      for (final entry in cases.entries) {
        final caseName = entry.key;
        final data = entry.value as Map<String, dynamic>;
        final rawInput = data['input'] as Map<String, dynamic>;

        final result = engine.evaluate(
          FuzzyInput(
            gpa: (rawInput['gpa'] as num).toDouble(),
            attendance: (rawInput['att'] as num).toDouble(),
            selfEfficacy: (rawInput['se'] as num).toDouble(),
          ),
        );

        final gpaMem = data['gpaMem'] as List<dynamic>;
        final attMem = data['attMem'] as List<dynamic>;
        final seMem = data['seMem'] as List<dynamic>;

        expect(
          result.gpaMembership.low,
          closeTo((gpaMem[0] as num).toDouble(), tol),
          reason: '$caseName gpaMem.low',
        );
        expect(
          result.gpaMembership.medium,
          closeTo((gpaMem[1] as num).toDouble(), tol),
          reason: '$caseName gpaMem.medium',
        );
        expect(
          result.gpaMembership.high,
          closeTo((gpaMem[2] as num).toDouble(), tol),
          reason: '$caseName gpaMem.high',
        );

        expect(
          result.attendanceMembership.low,
          closeTo((attMem[0] as num).toDouble(), tol),
          reason: '$caseName attMem.low',
        );
        expect(
          result.attendanceMembership.medium,
          closeTo((attMem[1] as num).toDouble(), tol),
          reason: '$caseName attMem.medium',
        );
        expect(
          result.attendanceMembership.high,
          closeTo((attMem[2] as num).toDouble(), tol),
          reason: '$caseName attMem.high',
        );

        expect(
          result.selfEfficacyMembership.low,
          closeTo((seMem[0] as num).toDouble(), tol),
          reason: '$caseName seMem.low',
        );
        expect(
          result.selfEfficacyMembership.medium,
          closeTo((seMem[1] as num).toDouble(), tol),
          reason: '$caseName seMem.medium',
        );
        expect(
          result.selfEfficacyMembership.high,
          closeTo((seMem[2] as num).toDouble(), tol),
          reason: '$caseName seMem.high',
        );

        final expectedActive = data['active'] as List<dynamic>;
        final actualActive = result.activeRules;
        expect(
          actualActive.length,
          expectedActive.length,
          reason: '$caseName activeRules length',
        );

        for (var i = 0; i < expectedActive.length; i++) {
          final expRule = expectedActive[i] as Map<String, dynamic>;
          final actRule = actualActive[i];
          expect(
            actRule.rule.ruleNumber,
            expRule['n'],
            reason: '$caseName active[$i] ruleNumber',
          );
          expect(
            actRule.alphaPredicate,
            closeTo((expRule['a'] as num).toDouble(), tol),
            reason: '$caseName active[$i] alpha',
          );
          expect(
            actRule.crispZ,
            closeTo((expRule['z'] as num).toDouble(), tol),
            reason: '$caseName active[$i] crispZ',
          );
        }

        expect(
          result.sumAlpha,
          closeTo((data['sumAlpha'] as num).toDouble(), tol),
          reason: '$caseName sumAlpha',
        );
        expect(
          result.sumAlphaZ,
          closeTo((data['sumAlphaZ'] as num).toDouble(), tol),
          reason: '$caseName sumAlphaZ',
        );
        expect(
          result.finalScore,
          closeTo((data['finalScore'] as num).toDouble(), tol),
          reason: '$caseName finalScore',
        );
        expect(
          result.priorityCategory?.name,
          data['category'],
          reason: '$caseName category',
        );
      }
    });

    test('matches manual Tsukamoto calculation for overlapping inputs', () {
      final result = engine.evaluate(
        const FuzzyInput(gpa: 2.50, attendance: 77.5, selfEfficacy: 2.75),
      );
      const a1 = 1.0 / 3.0;
      const a2 = 0.25;
      const z1 = 50.0 + (50.0 * a1);
      const z2 = 50.0 + (50.0 * a2);
      const expectedZ = (a1 * z1 + a2 * z2) / (a1 + a2);

      expect(result.status, TsukamotoStatus.success);
      expect(result.activeRules.length, 2);
      expect(result.sumAlpha, closeTo(a1 + a2, tol));
      expect(result.finalScore, closeTo(expectedZ, tol));
    });

    test(
      'verifies OutputThresholds exact boundary classification (35.0 and 65.0)',
      () {
        final thresholds = TsukamotoConfig.simulationDraft.outputThresholds!;
        expect(thresholds.classify(35.0), PriorityCategory.low);
        expect(thresholds.classify(35.0001), PriorityCategory.medium);
        expect(thresholds.classify(65.0), PriorityCategory.medium);
        expect(thresholds.classify(65.0001), PriorityCategory.high);
      },
    );

    test(
      'returns noActiveRules (and null finalScore) when sum(alpha_i) == 0',
      () {
        final gapConfig = TsukamotoConfig(
          configVersion: 'test-gap',
          isSimulationMode: true,
          validationNote: 'test',
          gpaSets: const VariableFuzzySets(
            variableName: 'IPK',
            domainLabel: '0–4',
            low: LeftShoulderMF(flatEnd: 1.0, zeroStart: 1.5),
            medium: TriangularMF(left: 2.5, peak: 3.0, right: 3.5),
            high: RightShoulderMF(zeroEnd: 3.5, flatStart: 4.0),
          ),
          attendanceSets: TsukamotoConfig.simulationDraft.attendanceSets,
          selfEfficacySets: TsukamotoConfig.simulationDraft.selfEfficacySets,
          lowPriorityConsequent:
              TsukamotoConfig.simulationDraft.lowPriorityConsequent,
          highPriorityConsequent:
              TsukamotoConfig.simulationDraft.highPriorityConsequent,
          rules: TsukamotoConfig.simulationDraft.rules,
        );

        final result = engine.evaluate(
          const FuzzyInput(gpa: 2.0, attendance: 75.0, selfEfficacy: 2.5),
          config: gapConfig,
        );

        expect(result.status, TsukamotoStatus.noActiveRules);
        expect(result.activeRules, isEmpty);
        expect(result.sumAlpha, 0.0);
        expect(result.finalScore, isNull);
        expect(result.priorityCategory, isNull);
      },
    );

    test('throws ArgumentError when input is outside domain or non-finite', () {
      expect(
        () => engine.evaluate(
          const FuzzyInput(gpa: 4.5, attendance: 80.0, selfEfficacy: 3.0),
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.evaluate(
          const FuzzyInput(gpa: 3.0, attendance: 105.0, selfEfficacy: 3.0),
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.evaluate(
          const FuzzyInput(gpa: 3.0, attendance: 80.0, selfEfficacy: 0.5),
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.evaluate(
          const FuzzyInput(gpa: 3.0, attendance: 80.0, selfEfficacy: 75.0),
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.evaluate(
          const FuzzyInput(
            gpa: double.nan,
            attendance: 80.0,
            selfEfficacy: 3.0,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.evaluate(
          const FuzzyInput(
            gpa: double.infinity,
            attendance: 80.0,
            selfEfficacy: 3.0,
          ),
        ),
        throwsArgumentError,
      );
    });
  });
}
