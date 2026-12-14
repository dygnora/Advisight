import '../../../students/domain/entities/data_completeness.dart';

/// Linguistic levels used for the three fuzzy input variables.
enum FuzzyLevel {
  low('Rendah'),
  medium('Sedang'),
  high('Tinggi');

  const FuzzyLevel(this.label);
  final String label;
}

/// Monotonic consequent fuzzy sets for Fuzzy Tsukamoto output (domain 0–100).
enum OutputConsequent {
  lowPriority('Prioritas Rendah'),
  highPriority('Prioritas Tinggi');

  const OutputConsequent(this.label);
  final String label;
}

/// Final priority classification mapped from crisp score Z* (0–100).
enum PriorityCategory {
  low('Rendah'),
  medium('Sedang'),
  high('Tinggi');

  const PriorityCategory(this.label);
  final String label;
}

enum TsukamotoStatus { success, noActiveRules }

/// Crisp numerical inputs for the Fuzzy Tsukamoto evaluation.
class FuzzyInput {
  const FuzzyInput({
    required this.gpa,
    required this.attendance,
    required this.selfEfficacy,
  });

  final double gpa;
  final double attendance;
  final double selfEfficacy;
}

/// Fuzzification degrees for a single input variable across Low, Medium, High.
class VariableMembership {
  const VariableMembership({
    required this.low,
    required this.medium,
    required this.high,
  });

  final double low;
  final double medium;
  final double high;

  double degreeFor(FuzzyLevel level) {
    return switch (level) {
      FuzzyLevel.low => low,
      FuzzyLevel.medium => medium,
      FuzzyLevel.high => high,
    };
  }
}

/// Single IF–THEN rule in the 27-rule Tsukamoto rule base.
class TsukamotoRule {
  const TsukamotoRule({
    required this.ruleNumber,
    required this.gpaLevel,
    required this.attendanceLevel,
    required this.selfEfficacyLevel,
    required this.consequent,
    this.rationale,
  });

  final int ruleNumber;
  final FuzzyLevel gpaLevel;
  final FuzzyLevel attendanceLevel;
  final FuzzyLevel selfEfficacyLevel;
  final OutputConsequent consequent;
  final String? rationale;

  String get expression =>
      'JIKA IPK ${gpaLevel.label} DAN Kehadiran ${attendanceLevel.label} '
      'DAN Self-Efficacy ${selfEfficacyLevel.label} '
      'MAKA ${consequent.label}';
}

/// Detailed evaluation record of a single rule during inference.
class RuleEvaluation {
  const RuleEvaluation({
    required this.rule,
    required this.gpaDegree,
    required this.attendanceDegree,
    required this.selfEfficacyDegree,
    required this.alphaPredicate,
    required this.crispZ,
    required this.weightedContribution,
  });

  final TsukamotoRule rule;
  final double gpaDegree;
  final double attendanceDegree;
  final double selfEfficacyDegree;
  final double alphaPredicate;
  final double crispZ;
  final double weightedContribution;

  bool get isActive => alphaPredicate > 0.0;
}

/// Explicit score cutoffs for mapping Z* (0–100) into 3 priority categories.
class OutputThresholds {
  const OutputThresholds({
    required this.lowMaxInclusive,
    required this.mediumMaxInclusive,
  });

  final double lowMaxInclusive;
  final double mediumMaxInclusive;

  PriorityCategory classify(double score) {
    if (score <= lowMaxInclusive) return PriorityCategory.low;
    if (score <= mediumMaxInclusive) return PriorityCategory.medium;
    return PriorityCategory.high;
  }
}

/// Full transparent output of a Fuzzy Tsukamoto calculation.
class TsukamotoResult {
  const TsukamotoResult({
    required this.status,
    required this.input,
    required this.gpaMembership,
    required this.attendanceMembership,
    required this.selfEfficacyMembership,
    required this.ruleEvaluations,
    required this.sumAlpha,
    required this.sumAlphaZ,
    required this.finalScore,
    required this.priorityCategory,
    required this.configVersion,
    required this.isSimulationMode,
    required this.evaluatedAt,
  });

  final TsukamotoStatus status;
  final FuzzyInput input;
  final VariableMembership gpaMembership;
  final VariableMembership attendanceMembership;
  final VariableMembership selfEfficacyMembership;
  final List<RuleEvaluation> ruleEvaluations;
  final double sumAlpha;
  final double sumAlphaZ;
  final double? finalScore;
  final PriorityCategory? priorityCategory;
  final String configVersion;
  final bool isSimulationMode;
  final DateTime evaluatedAt;

  List<RuleEvaluation> get activeRules =>
      ruleEvaluations.where((r) => r.isActive).toList();
}

/// Structured, natural, and supportive interpretation and follow-up guidance
/// grounded strictly in observed academic indicators and Fuzzy Tsukamoto results.
class MentoringGuidance {
  const MentoringGuidance({
    required this.subBandLabel,
    required this.urgencyFrame,
    required this.headline,
    required this.interpretation,
    required this.contributingFactors,
    required this.followUpSuggestions,
    required this.literatureBasis,
  });

  final String subBandLabel;
  final String urgencyFrame;
  final String headline;
  final String interpretation;
  final List<String> contributingFactors;
  final List<String> followUpSuggestions;
  final List<String> literatureBasis;
}

enum FuzzyAnalysisExecutionStatus {
  success,
  incompleteData,
  noActiveRules,
  error,
}

/// Integrated Fuzzy Tsukamoto analysis outcome bound to a student's
/// [MethodReadiness] status without altering engine internals.
class FuzzyAnalysisOutcome {
  const FuzzyAnalysisOutcome({
    required this.status,
    required this.readiness,
    this.result,
    this.guidance,
    this.errorMessage,
    required this.evaluatedAt,
  });

  factory FuzzyAnalysisOutcome.success({
    required MethodReadiness readiness,
    required TsukamotoResult result,
    required MentoringGuidance guidance,
  }) {
    return FuzzyAnalysisOutcome(
      status: FuzzyAnalysisExecutionStatus.success,
      readiness: readiness,
      result: result,
      guidance: guidance,
      evaluatedAt: result.evaluatedAt,
    );
  }

  factory FuzzyAnalysisOutcome.incomplete({
    required MethodReadiness readiness,
    DateTime? evaluatedAt,
  }) {
    return FuzzyAnalysisOutcome(
      status: FuzzyAnalysisExecutionStatus.incompleteData,
      readiness: readiness,
      errorMessage: readiness.summaryMessage,
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  factory FuzzyAnalysisOutcome.noActiveRules({
    required MethodReadiness readiness,
    required TsukamotoResult result,
  }) {
    return FuzzyAnalysisOutcome(
      status: FuzzyAnalysisExecutionStatus.noActiveRules,
      readiness: readiness,
      result: result,
      errorMessage:
          'Data lengkap, namun tidak ada aturan Fuzzy yang aktif (∑αᵢ = 0) pada konfigurasi ${result.configVersion}.',
      evaluatedAt: result.evaluatedAt,
    );
  }

  factory FuzzyAnalysisOutcome.error({
    required MethodReadiness readiness,
    required String errorMessage,
    DateTime? evaluatedAt,
  }) {
    return FuzzyAnalysisOutcome(
      status: FuzzyAnalysisExecutionStatus.error,
      readiness: readiness,
      errorMessage: errorMessage,
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  final FuzzyAnalysisExecutionStatus status;
  final MethodReadiness readiness;
  final TsukamotoResult? result;
  final MentoringGuidance? guidance;
  final String? errorMessage;
  final DateTime evaluatedAt;

  bool get isSuccess => status == FuzzyAnalysisExecutionStatus.success;
}
