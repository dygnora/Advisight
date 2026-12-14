import 'dart:math' as math;

import '../config/tsukamoto_config.dart';
import '../entities/fuzzy_models.dart';
import 'tsukamoto_defuzzifier.dart';

/// Pure Dart implementation of the Fuzzy Tsukamoto inference engine
/// ported faithfully from AkademikFT.
class TsukamotoEngine {
  const TsukamotoEngine({this.defuzzifier = const TsukamotoDefuzzifier()});

  final TsukamotoDefuzzifier defuzzifier;

  /// Evaluates [input] using [config] through:
  /// 1. Fuzzification
  /// 2. 27-rule evaluation with MIN (AND) operator & monotonic z_i inversion
  /// 3. Weighted-average defuzzification Z* = sum(alpha_i * z_i) / sum(alpha_i)
  TsukamotoResult evaluate(
    FuzzyInput input, {
    TsukamotoConfig? config,
    DateTime? evaluatedAt,
  }) {
    _validateInput(input);
    final cfg = config ?? TsukamotoConfig.simulationDraft;

    // 1. Fuzzification
    final gpaMem = cfg.gpaSets.fuzzify(input.gpa);
    final attMem = cfg.attendanceSets.fuzzify(input.attendance);
    final effMem = cfg.selfEfficacySets.fuzzify(input.selfEfficacy);

    // 2. Inference & Monotonic Consequent Calculation
    final evaluations = <RuleEvaluation>[];
    var sumAlpha = 0.0;
    var sumAlphaZ = 0.0;

    for (final rule in cfg.rules) {
      final muGpa = gpaMem.degreeFor(rule.gpaLevel);
      final muAtt = attMem.degreeFor(rule.attendanceLevel);
      final muEff = effMem.degreeFor(rule.selfEfficacyLevel);

      final alpha = math.min(muGpa, math.min(muAtt, muEff));
      final crispZ = cfg.consequentFor(rule.consequent).invert(alpha);
      final weighted = alpha * crispZ;

      if (alpha > 0.0) {
        sumAlpha += alpha;
        sumAlphaZ += weighted;
      }

      evaluations.add(
        RuleEvaluation(
          rule: rule,
          gpaDegree: muGpa,
          attendanceDegree: muAtt,
          selfEfficacyDegree: muEff,
          alphaPredicate: alpha,
          crispZ: crispZ,
          weightedContribution: weighted,
        ),
      );
    }

    // 3. Defuzzification with explicit guard against sum(alpha_i) == 0
    final defuzz = defuzzifier.defuzzify(
      sumAlpha: sumAlpha,
      sumAlphaZ: sumAlphaZ,
      outputThresholds: cfg.outputThresholds,
    );

    return TsukamotoResult(
      status: defuzz.status,
      input: input,
      gpaMembership: gpaMem,
      attendanceMembership: attMem,
      selfEfficacyMembership: effMem,
      ruleEvaluations: List.unmodifiable(evaluations),
      sumAlpha: defuzz.sumAlpha,
      sumAlphaZ: defuzz.sumAlphaZ,
      finalScore: defuzz.finalScore,
      priorityCategory: defuzz.priorityCategory,
      configVersion: cfg.configVersion,
      isSimulationMode: cfg.isSimulationMode,
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  void _validateInput(FuzzyInput input) {
    if (!input.gpa.isFinite || input.gpa < 0.0 || input.gpa > 4.0) {
      throw ArgumentError.value(
        input.gpa,
        'gpa',
        'IPK harus berada di 0.00–4.00',
      );
    }
    if (!input.attendance.isFinite ||
        input.attendance < 0.0 ||
        input.attendance > 100.0) {
      throw ArgumentError.value(
        input.attendance,
        'attendance',
        'Kehadiran harus berada di 0–100',
      );
    }
    if (!input.selfEfficacy.isFinite ||
        input.selfEfficacy < 1.0 ||
        input.selfEfficacy > 4.0) {
      throw ArgumentError.value(
        input.selfEfficacy,
        'selfEfficacy',
        'Academic Self-Efficacy harus berada di 1.00–4.00',
      );
    }
  }
}
