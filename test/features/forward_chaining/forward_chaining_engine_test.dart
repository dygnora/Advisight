import 'dart:convert';
import 'dart:io';

import 'package:advisight/features/forward_chaining/domain/config/default_knowledge_base.dart';
import 'package:advisight/features/forward_chaining/domain/config/fact_threshold_config.dart';
import 'package:advisight/features/forward_chaining/domain/engine/forward_chaining_engine.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/services/recommendation_presentation_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = ForwardChainingEngine();
  final goldenJson = jsonDecode(
    File('test/fixtures/akademikfc_golden.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('FactExtractor', () {
    const extractor = FactExtractor();

    test('extracts expected facts below, at, and above thresholds', () {
      // Strictly below every threshold
      expect(
        extractor.extractInitialFacts(
          const AcademicInput(gpa: 2.74, attendance: 74.9, selfEfficacy: 2.49),
        ),
        equals([
          'IPK_PERLU_PERHATIAN',
          'KEHADIRAN_DI_BAWAH_STANDAR',
          'SE_RENDAH',
        ]),
      );

      // Exact lower thresholds
      expect(
        extractor.extractInitialFacts(
          const AcademicInput(gpa: 2.75, attendance: 75.0, selfEfficacy: 2.50),
        ),
        equals(['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG']),
      );

      // Exact upper IPK threshold & just below SE high
      expect(
        extractor.extractInitialFacts(
          const AcademicInput(
            gpa: 3.50,
            attendance: 75.0,
            selfEfficacy: 3.2499,
          ),
        ),
        equals(['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG']),
      );

      // Above IPK moderate & at/above SE high
      expect(
        extractor.extractInitialFacts(
          const AcademicInput(gpa: 3.51, attendance: 92.0, selfEfficacy: 3.25),
        ),
        equals(['IPK_TINGGI', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_TINGGI']),
      );
    });

    test('throws ArgumentError on out-of-range or non-finite inputs', () {
      expect(
        () => extractor.extractInitialFacts(
          const AcademicInput(gpa: 4.5, attendance: 80, selfEfficacy: 3.0),
        ),
        throwsArgumentError,
      );
      expect(
        () => extractor.extractInitialFacts(
          const AcademicInput(gpa: 3.0, attendance: 80, selfEfficacy: 75.0),
        ),
        throwsArgumentError,
      );
      expect(
        () => extractor.extractInitialFacts(
          const AcademicInput(
            gpa: double.nan,
            attendance: 80,
            selfEfficacy: 3.0,
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => extractor.extractInitialFacts(
          const AcademicInput(
            gpa: 3.0,
            attendance: double.infinity,
            selfEfficacy: 3.0,
          ),
        ),
        throwsArgumentError,
      );
    });
  });

  group('DefaultKnowledgeBase.simulationDraft v1.0', () {
    test('matches AkademikFC KB structure and excludes R17-R21 completely', () {
      const kb = DefaultKnowledgeBase.simulationDraft;
      final goldenKb = goldenJson['kb'] as Map<String, dynamic>;

      expect(kb.version, goldenKb['version']);
      expect(kb.isSimulationMode, goldenKb['isSimulationMode']);

      final goldenFacts = goldenKb['facts'] as List<dynamic>;
      expect(kb.facts.length, goldenFacts.length);
      for (var i = 0; i < goldenFacts.length; i++) {
        final gf = goldenFacts[i] as Map<String, dynamic>;
        expect(kb.facts[i].code, gf['code']);
        expect(kb.facts[i].type.dbValue, gf['type']);
      }

      final goldenRules = goldenKb['rules'] as List<dynamic>;
      expect(kb.rules.length, 16);
      expect(kb.rules.length, goldenRules.length);
      for (var i = 0; i < goldenRules.length; i++) {
        final gr = goldenRules[i] as Map<String, dynamic>;
        final ar = kb.rules[i];
        expect(ar.code, gr['code']);
        expect(ar.conditions, gr['conditions']);
        expect(ar.conclusions, gr['conclusions']);
        expect(ar.priorityOrder, gr['priorityOrder']);
        expect(ar.isActive, gr['isActive']);
      }

      final goldenRecs = goldenKb['recommendations'] as List<dynamic>;
      expect(kb.recommendations.length, goldenRecs.length);
      for (var i = 0; i < goldenRecs.length; i++) {
        final gre = goldenRecs[i] as Map<String, dynamic>;
        final arec = kb.recommendations[i];
        expect(arec.code, gre['code']);
        expect(arec.triggerFactCode, gre['triggerFactCode']);
        expect(arec.priorityOrder, gre['priorityOrder']);
        expect(arec.isActive, gre['isActive']);
      }

      // Explicitly ensure R17-R21 and consultation facts are absent
      final ruleCodes = kb.rules.map((r) => r.code).toSet();
      for (final forbidden in ['R17', 'R18', 'R19', 'R20', 'R21']) {
        expect(ruleCodes, isNot(contains(forbidden)));
      }
      expect(kb.facts.where((f) => f.code.startsWith('KONSULTASI_')), isEmpty);
    });

    test('never triggers R17-R21 even if consultation facts are injected', () {
      final result = engine.evaluateFacts(const [
        'IPK_PERLU_PERHATIAN',
        'KEHADIRAN_MEMENUHI_STANDAR',
        'SE_TINGGI',
        'KONSULTASI_KENDALA_BEBAN_SKS',
        'KONSULTASI_BELUM_ADA_RENCANA_STUDI',
        'KONSULTASI_KENDALA_PRAKTIS_KEHADIRAN',
        'KONSULTASI_BERSEDIA_PENDAMPINGAN',
        'KONSULTASI_MINAT_PENGAYAAN',
      ]);

      expect(result.status, InferenceStatus.complete);
      expect(result.firedRuleCodes, equals(['R02', 'R12']));
      for (final forbiddenGoal in [
        'GOAL_PENYESUAIAN_BEBAN_SKS',
        'GOAL_PENYUSUNAN_RENCANA_STUDI',
        'GOAL_KOORDINASI_KENDALA_KEHADIRAN',
        'GOAL_PENDAMPINGAN_TERJADWAL',
        'GOAL_PENGAYAAN_AKADEMIK',
      ]) {
        expect(result.derivedFacts, isNot(contains(forbiddenGoal)));
      }
      for (final rec in result.recommendations) {
        expect(
          rec.recommendation.code,
          isNot(
            anyOf(
              'REC_PENYESUAIAN_BEBAN_SKS',
              'REC_PENYUSUNAN_RENCANA_STUDI',
              'REC_KOORDINASI_KENDALA_KEHADIRAN',
              'REC_PENDAMPINGAN_TERJADWAL',
              'REC_PENGAYAAN_AKADEMIK',
            ),
          ),
        );
      }
    });
  });

  group('Individual R01-R16 Activation Verification', () {
    test('each rule R01-R16 can fire and produce its exact conclusions', () {
      // Stage 1 rules R01-R09 tested via direct minimal initial facts
      final stage1Cases = <String, (List<String>, List<String>, List<String>)>{
        'R01': (
          ['IPK_PERLU_PERHATIAN', 'KEHADIRAN_DI_BAWAH_STANDAR'],
          ['R01', 'R11'],
          [
            'INDIKASI_EVALUASI_PRIORITAS',
            'GOAL_EVALUASI_AKADEMIK',
            'GOAL_PEMANTAUAN_KEHADIRAN',
          ],
        ),
        'R02': (
          ['IPK_PERLU_PERHATIAN', 'KEHADIRAN_MEMENUHI_STANDAR'],
          ['R02', 'R12'],
          [
            'INDIKASI_PENDAMPINGAN_STRATEGI_STUDI',
            'GOAL_EVALUASI_AKADEMIK',
            'GOAL_STRATEGI_BELAJAR',
          ],
        ),
        'R03': (
          ['IPK_CUKUP', 'KEHADIRAN_DI_BAWAH_STANDAR'],
          ['R03', 'R13'],
          ['INDIKASI_PEMANTAUAN_KEHADIRAN', 'GOAL_PEMANTAUAN_KEHADIRAN'],
        ),
        'R04': (
          ['IPK_TINGGI', 'KEHADIRAN_DI_BAWAH_STANDAR'],
          ['R04', 'R13'],
          ['INDIKASI_PEMANTAUAN_KEHADIRAN', 'GOAL_PEMANTAUAN_KEHADIRAN'],
        ),
        'R05': (
          ['SE_RENDAH'],
          ['R05', 'R14'],
          ['INDIKASI_DUKUNGAN_SELF_EFFICACY', 'GOAL_DUKUNGAN_SELF_EFFICACY'],
        ),
        'R06': (
          ['IPK_TINGGI', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_TINGGI'],
          ['R06', 'R15'],
          ['INDIKASI_KONDISI_BAIK', 'GOAL_PEMELIHARAAN_PRESTASI'],
        ),
        'R07': (
          ['IPK_TINGGI', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG'],
          ['R07', 'R15'],
          ['INDIKASI_KONDISI_BAIK', 'GOAL_PEMELIHARAAN_PRESTASI'],
        ),
        'R08': (
          ['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_TINGGI'],
          ['R08', 'R16'],
          ['INDIKASI_KONSULTASI_BERKALA', 'GOAL_PEMELIHARAAN_PRESTASI'],
        ),
        'R09': (
          ['IPK_CUKUP', 'KEHADIRAN_MEMENUHI_STANDAR', 'SE_SEDANG'],
          ['R09', 'R16'],
          ['INDIKASI_KONSULTASI_BERKALA', 'GOAL_PEMELIHARAAN_PRESTASI'],
        ),
      };

      for (final entry in stage1Cases.entries) {
        final (facts, expectedRules, expectedDerived) = entry.value;
        final res = engine.evaluateFacts(facts);
        expect(res.firedRuleCodes, equals(expectedRules), reason: entry.key);
        expect(
          res.derivedFacts,
          equals(expectedDerived),
          reason: '${entry.key} derived',
        );
      }

      // Stage 2 rules R10-R16 tested from derived preconditions
      final r10Res = engine.evaluateFacts([
        'INDIKASI_EVALUASI_PRIORITAS',
        'INDIKASI_DUKUNGAN_SELF_EFFICACY',
      ]);
      expect(r10Res.firedRuleCodes, equals(['R10', 'R11', 'R14']));
      expect(
        r10Res.derivedFacts,
        equals([
          'GOAL_KONSULTASI_TERPADU',
          'GOAL_EVALUASI_AKADEMIK',
          'GOAL_PEMANTAUAN_KEHADIRAN',
          'GOAL_DUKUNGAN_SELF_EFFICACY',
        ]),
      );

      final r11Res = engine.evaluateFacts(['INDIKASI_EVALUASI_PRIORITAS']);
      expect(r11Res.firedRuleCodes, equals(['R11']));

      final r12Res = engine.evaluateFacts([
        'INDIKASI_PENDAMPINGAN_STRATEGI_STUDI',
      ]);
      expect(r12Res.firedRuleCodes, equals(['R12']));

      final r13Res = engine.evaluateFacts(['INDIKASI_PEMANTAUAN_KEHADIRAN']);
      expect(r13Res.firedRuleCodes, equals(['R13']));

      final r14Res = engine.evaluateFacts(['INDIKASI_DUKUNGAN_SELF_EFFICACY']);
      expect(r14Res.firedRuleCodes, equals(['R14']));

      final r15Res = engine.evaluateFacts(['INDIKASI_KONDISI_BAIK']);
      expect(r15Res.firedRuleCodes, equals(['R15']));

      final r16Res = engine.evaluateFacts(['INDIKASI_KONSULTASI_BERKALA']);
      expect(r16Res.firedRuleCodes, equals(['R16']));
    });
  });

  group('AkademikFC Golden Regression (24 Vectors)', () {
    test('matches AkademikFC initial/derived facts, iterations, fired rules, and recommendations identically across all 24 vectors', () {
      final cases = goldenJson['cases'] as Map<String, dynamic>;
      expect(cases.length, 24);

      final allFiredRules = <String>{};

      for (final entry in cases.entries) {
        final caseName = entry.key;
        final data = entry.value as Map<String, dynamic>;
        final rawInput = data['input'] as Map<String, dynamic>;

        final res = engine.evaluateInput(
          AcademicInput(
            gpa: (rawInput['gpa'] as num).toDouble(),
            attendance: (rawInput['att'] as num).toDouble(),
            selfEfficacy: (rawInput['se'] as num).toDouble(),
          ),
        );

        expect(res.status.dbValue, data['status'], reason: '$caseName status');
        expect(res.kbVersion, data['kbVersion'], reason: '$caseName kbVersion');
        expect(
          res.initialFacts,
          data['initialFacts'],
          reason: '$caseName initialFacts',
        );
        expect(
          res.derivedFacts,
          data['derivedFacts'],
          reason: '$caseName derivedFacts',
        );
        expect(
          res.finalWorkingMemory,
          data['finalWorkingMemory'],
          reason: '$caseName finalWorkingMemory',
        );
        expect(
          res.firedRuleCodes,
          data['firedRuleCodes'],
          reason: '$caseName firedRuleCodes',
        );
        allFiredRules.addAll(res.firedRuleCodes);

        final expIterations = data['iterations'] as List<dynamic>;
        expect(
          res.iterations.length,
          expIterations.length,
          reason: '$caseName iterations count',
        );
        for (var i = 0; i < expIterations.length; i++) {
          final expIt = expIterations[i] as Map<String, dynamic>;
          final actIt = res.iterations[i];
          expect(
            actIt.iterationNumber,
            expIt['n'],
            reason: '$caseName iter[$i] n',
          );
          expect(
            actIt.firedRuleCode,
            expIt['rule'],
            reason: '$caseName iter[$i] rule',
          );
          expect(
            actIt.matchedConditions,
            expIt['matched'],
            reason: '$caseName iter[$i] matched',
          );
          expect(
            actIt.producedFacts,
            expIt['produced'],
            reason: '$caseName iter[$i] produced',
          );
          expect(
            actIt.workingMemorySnapshot,
            expIt['snapshot'],
            reason: '$caseName iter[$i] snapshot',
          );
        }

        final expRecs = data['recommendations'] as List<dynamic>;
        expect(
          res.recommendations.length,
          expRecs.length,
          reason: '$caseName recommendations length',
        );
        for (var i = 0; i < expRecs.length; i++) {
          final expRec = expRecs[i] as Map<String, dynamic>;
          final actRec = res.recommendations[i];
          expect(
            actRec.recommendation.code,
            expRec['code'],
            reason: '$caseName rec[$i] code',
          );
          expect(
            actRec.recommendation.title,
            expRec['title'],
            reason: '$caseName rec[$i] title',
          );
          expect(
            actRec.triggeredByRuleCodes,
            expRec['triggeredBy'],
            reason: '$caseName rec[$i] triggeredBy',
          );
          expect(
            actRec.supportingFactCodes,
            expRec['supportingFacts'],
            reason: '$caseName rec[$i] supportingFacts',
          );

          final guidance = RecommendationPresentationHelper.guidanceFor(actRec);
          expect(
            guidance.whyAppears,
            expRec['whyAppears'],
            reason: '$caseName rec[$i] whyAppears',
          );
          expect(
            guidance.advisorSteps,
            expRec['advisorSteps'],
            reason: '$caseName rec[$i] advisorSteps',
          );
        }

        expect(
          RecommendationPresentationHelper.buildConditionSummary(res),
          data['conditionSummary'],
          reason: '$caseName conditionSummary',
        );
        expect(
          RecommendationPresentationHelper.buildPlainConditionBullets(res),
          data['plainBullets'],
          reason: '$caseName plainBullets',
        );
      }

      // Verify all 16 rules R01-R16 were covered across the 24 golden vectors.
      expect(allFiredRules.length, 16);
    });
  });

  group('Overlap, Duplicate Firing, Conflict Resolution & Edge Cases', () {
    test(
      'handles R10/R11/R14 overlap with exact provenance and deduplication',
      () {
        final result = engine.evaluateInput(
          const AcademicInput(gpa: 2.30, attendance: 65.0, selfEfficacy: 2.10),
        );

        expect(result.status, InferenceStatus.complete);
        expect(
          result.firedRuleCodes,
          equals(['R01', 'R05', 'R10', 'R11', 'R14']),
        );

        // R11 and R14 produce 0 newly added facts because R10 already asserted them,
        // yet they still record provenance on the overlapping goals.
        expect(result.iterations[3].firedRuleCode, 'R11');
        expect(result.iterations[3].producedFacts, isEmpty);
        expect(result.iterations[4].firedRuleCode, 'R14');
        expect(result.iterations[4].producedFacts, isEmpty);

        final recByCode = {
          for (final rec in result.recommendations)
            rec.recommendation.code: rec,
        };
        expect(recByCode.length, 4);
        expect(recByCode['REC_KONSULTASI_TERPADU']!.triggeredByRuleCodes, [
          'R10',
        ]);
        expect(recByCode['REC_EVALUASI_AKADEMIK']!.triggeredByRuleCodes, [
          'R10',
          'R11',
        ]);
        expect(recByCode['REC_PEMANTAUAN_KEHADIRAN']!.triggeredByRuleCodes, [
          'R10',
          'R11',
        ]);
        expect(recByCode['REC_DUKUNGAN_SELF_EFFICACY']!.triggeredByRuleCodes, [
          'R10',
          'R14',
        ]);
      },
    );

    test(
      'prevents duplicate firing and halts cyclic rules via refractoriness',
      () {
        const cyclicKb = KnowledgeBase(
          version: 'test-cyclic',
          isSimulationMode: true,
          validationNote: 'test',
          facts: [],
          rules: [
            ExpertRule(
              code: 'C1',
              name: 'A to B',
              description: 'A -> B',
              conditions: ['A'],
              conclusions: ['B'],
              priorityOrder: 1,
            ),
            ExpertRule(
              code: 'C2',
              name: 'B to A',
              description: 'B -> A',
              conditions: ['B'],
              conclusions: ['A'],
              priorityOrder: 2,
            ),
          ],
          recommendations: [],
        );

        final result = engine.evaluateFacts(['A'], knowledgeBase: cyclicKb);
        expect(result.status, InferenceStatus.noMatchingRule);
        expect(result.firedRuleCodes, equals(['C1', 'C2']));
        expect(result.iterations.length, 2);
      },
    );

    test('resolves competing priorities deterministically and restarts priority scan', () {
      // Scenario: Low-order rule R_LOW (priority 5) depends on X produced by R_PRODUCER (priority 20).
      // R_OTHER (priority 50) already matches A from the start.
      // Scan order: iter 1 fires R_PRODUCER (20 < 50), asserting X; scan restarts
      // so R_LOW (priority 5) fires BEFORE R_OTHER (priority 50)!
      const conflictKb = KnowledgeBase(
        version: 'test-priority',
        isSimulationMode: true,
        validationNote: 'test',
        facts: [],
        rules: [
          ExpertRule(
            code: 'R_OTHER',
            name: 'Lower priority A',
            description: 'A -> GOAL_B',
            conditions: ['A'],
            conclusions: ['GOAL_B'],
            priorityOrder: 50,
          ),
          ExpertRule(
            code: 'R_LOW',
            name: 'Highest priority unlocked after scan restart',
            description: 'X -> GOAL_A',
            conditions: ['X'],
            conclusions: ['GOAL_A'],
            priorityOrder: 5,
          ),
          ExpertRule(
            code: 'R_PRODUCER',
            name: 'Producer rule',
            description: 'A -> X',
            conditions: ['A'],
            conclusions: ['X'],
            priorityOrder: 20,
          ),
        ],
        recommendations: [
          Recommendation(
            code: 'REC_B',
            title: 'Rec B',
            category: 'Test',
            description: 'Desc B',
            actionSteps: ['Step B'],
            triggerFactCode: 'GOAL_B',
            priorityOrder: 20,
          ),
          Recommendation(
            code: 'REC_A',
            title: 'Rec A',
            category: 'Test',
            description: 'Desc A',
            actionSteps: ['Step A'],
            triggerFactCode: 'GOAL_A',
            priorityOrder: 10,
          ),
          // Duplicate recommendation code should be deduplicated cleanly
          Recommendation(
            code: 'REC_A',
            title: 'Rec A Duplicate',
            category: 'Test',
            description: 'Duplicate',
            actionSteps: ['Dup'],
            triggerFactCode: 'GOAL_A',
            priorityOrder: 15,
          ),
        ],
      );

      final res = engine.evaluateFacts(['A'], knowledgeBase: conflictKb);
      expect(res.status, InferenceStatus.complete);
      expect(res.firedRuleCodes, equals(['R_PRODUCER', 'R_LOW', 'R_OTHER']));
      expect(
        res.recommendations.map((r) => r.recommendation.code).toList(),
        equals(['REC_A', 'REC_B']),
      );
    });

    test('returns noMatchingRule when no rule conditions are satisfied', () {
      final res = engine.evaluateFacts(['UNKNOWN_FACT']);
      expect(res.status, InferenceStatus.noMatchingRule);
      expect(res.iterations, isEmpty);
      expect(res.recommendations, isEmpty);
    });

    test(
      'returns inferenceError when numeric input violates domain bounds',
      () {
        final res = engine.evaluateInput(
          const AcademicInput(gpa: -0.5, attendance: 80.0, selfEfficacy: 3.0),
        );
        expect(res.status, InferenceStatus.inferenceError);
        expect(res.errorMessage, isNotNull);
      },
    );
  });
}
