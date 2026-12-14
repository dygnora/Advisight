import '../../../students/domain/entities/data_completeness.dart';

/// Classification of facts within the Forward Chaining Working Memory.
enum FactType {
  initial('INITIAL', 'Fakta Awal'),
  derived('DERIVED', 'Fakta Turunan'),
  goal('GOAL', 'Fakta Tujuan');

  const FactType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static FactType fromDb(String value) {
    return FactType.values.firstWhere(
      (e) => e.dbValue == value.toUpperCase(),
      orElse: () => FactType.initial,
    );
  }
}

/// Low-level execution status returned by [ForwardChainingEngine].
enum InferenceStatus {
  complete('complete', 'Rekomendasi Tersedia'),
  incompleteData('incomplete_data', 'Data Belum Lengkap'),
  noMatchingRule('no_matching_rule', 'Tidak Ada Aturan Cocok'),
  inferenceError('inference_error', 'Kesalahan Inferensi');

  const InferenceStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static InferenceStatus fromDb(String value) {
    return InferenceStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => InferenceStatus.inferenceError,
    );
  }
}

/// Symbolic fact definition in the Forward Chaining knowledge base.
class Fact {
  const Fact({
    required this.code,
    required this.name,
    required this.description,
    required this.type,
    this.sourceVariable,
    this.evidenceNote,
  });

  final String code;
  final String name;
  final String description;
  final FactType type;
  final String? sourceVariable;
  final String? evidenceNote;
}

/// Production rule (`IF` all [conditions] hold `THEN` assert [conclusions]).
class ExpertRule {
  const ExpertRule({
    required this.code,
    required this.name,
    required this.description,
    required this.conditions,
    required this.conclusions,
    this.priorityOrder = 100,
    this.validationStatus = 'DRAFT',
    this.isActive = true,
  });

  final String code;
  final String name;
  final String description;
  final List<String> conditions;
  final List<String> conclusions;
  final int priorityOrder;
  final String validationStatus;
  final bool isActive;
}

/// Actionable mentoring recommendation mapped to a `GOAL_*` trigger fact.
class Recommendation {
  const Recommendation({
    required this.code,
    required this.title,
    required this.category,
    required this.description,
    required this.actionSteps,
    required this.triggerFactCode,
    this.priorityOrder = 100,
    this.isActive = true,
  });

  final String code;
  final String title;
  final String category;
  final String description;
  final List<String> actionSteps;
  final String triggerFactCode;
  final int priorityOrder;
  final bool isActive;
}

/// Recommendation matched during inference together with rule/fact provenance.
class ResolvedRecommendation {
  const ResolvedRecommendation({
    required this.recommendation,
    required this.triggeredByRuleCodes,
    required this.supportingFactCodes,
  });

  final Recommendation recommendation;
  final List<String> triggeredByRuleCodes;
  final List<String> supportingFactCodes;
}

/// Trace of a single rule-firing step in the Forward Chaining loop.
class InferenceIteration {
  const InferenceIteration({
    required this.iterationNumber,
    required this.firedRuleCode,
    required this.firedRuleName,
    required this.matchedConditions,
    required this.producedFacts,
    required this.workingMemorySnapshot,
  });

  final int iterationNumber;
  final String firedRuleCode;
  final String firedRuleName;
  final List<String> matchedConditions;
  final List<String> producedFacts;
  final List<String> workingMemorySnapshot;
}

/// Validated numerical academic indicators fed into [FactExtractor].
class AcademicInput {
  const AcademicInput({
    required this.gpa,
    required this.attendance,
    required this.selfEfficacy,
  });

  final double gpa;
  final double attendance;
  final double selfEfficacy;
}

enum KnowledgeBaseSource {
  localFallback('local_fallback', 'Fallback Lokal (DefaultKnowledgeBase)'),
  supabase('supabase', 'Database Supabase');

  const KnowledgeBaseSource(this.dbValue, this.label);

  final String dbValue;
  final String label;
}

/// Immutable container for facts, rules, and recommendation definitions.
class KnowledgeBase {
  const KnowledgeBase({
    required this.version,
    required this.isSimulationMode,
    required this.validationNote,
    required this.facts,
    required this.rules,
    required this.recommendations,
    this.source = KnowledgeBaseSource.localFallback,
  });

  final String version;
  final bool isSimulationMode;
  final String validationNote;
  final List<Fact> facts;
  final List<ExpertRule> rules;
  final List<Recommendation> recommendations;
  final KnowledgeBaseSource source;

  Fact? findFact(String code) {
    for (final fact in facts) {
      if (fact.code == code) return fact;
    }
    return null;
  }
}

/// Raw Forward Chaining output matching AkademikFC structure.
class ForwardChainingResult {
  const ForwardChainingResult({
    required this.status,
    required this.kbVersion,
    required this.initialFacts,
    required this.derivedFacts,
    required this.finalWorkingMemory,
    required this.iterations,
    required this.recommendations,
    this.errorMessage,
  });

  final InferenceStatus status;
  final String kbVersion;
  final List<String> initialFacts;
  final List<String> derivedFacts;
  final List<String> finalWorkingMemory;
  final List<InferenceIteration> iterations;
  final List<ResolvedRecommendation> recommendations;
  final String? errorMessage;

  List<String> get firedRuleCodes =>
      iterations.map((e) => e.firedRuleCode).toList(growable: false);
}

/// Structured, non-judgmental Indonesian narrative explaining a recommendation
/// for Academic Advisors (Dosen PA).
class RecommendationGuidance {
  const RecommendationGuidance({
    required this.whyAppears,
    required this.advisorSteps,
    required this.studentSteps,
  });

  final String whyAppears;
  final List<String> advisorSteps;
  final List<String> studentSteps;
}

enum FcAnalysisExecutionStatus {
  success,
  incompleteData,
  noMatchingRule,
  error,
}

/// Integrated Forward Chaining outcome bound to a student's independent
/// [MethodReadiness] without running inference when inputs are incomplete.
class FcAnalysisOutcome {
  const FcAnalysisOutcome({
    required this.status,
    required this.readiness,
    this.result,
    this.conditionSummary,
    this.conditionBullets = const [],
    this.recommendationGuidances = const {},
    this.errorMessage,
    required this.evaluatedAt,
  });

  factory FcAnalysisOutcome.success({
    required MethodReadiness readiness,
    required ForwardChainingResult result,
    required String conditionSummary,
    required List<String> conditionBullets,
    required Map<String, RecommendationGuidance> recommendationGuidances,
    DateTime? evaluatedAt,
  }) {
    return FcAnalysisOutcome(
      status: FcAnalysisExecutionStatus.success,
      readiness: readiness,
      result: result,
      conditionSummary: conditionSummary,
      conditionBullets: List.unmodifiable(conditionBullets),
      recommendationGuidances: Map.unmodifiable(recommendationGuidances),
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  factory FcAnalysisOutcome.incomplete({
    required MethodReadiness readiness,
    DateTime? evaluatedAt,
  }) {
    return FcAnalysisOutcome(
      status: FcAnalysisExecutionStatus.incompleteData,
      readiness: readiness,
      errorMessage: readiness.summaryMessage,
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  factory FcAnalysisOutcome.noMatchingRule({
    required MethodReadiness readiness,
    required ForwardChainingResult result,
    required String conditionSummary,
    required List<String> conditionBullets,
    DateTime? evaluatedAt,
  }) {
    return FcAnalysisOutcome(
      status: FcAnalysisExecutionStatus.noMatchingRule,
      readiness: readiness,
      result: result,
      conditionSummary: conditionSummary,
      conditionBullets: List.unmodifiable(conditionBullets),
      errorMessage:
          'Data lengkap, namun kombinasi kondisi saat ini belum tercakup pada aturan Forward Chaining ${result.kbVersion}.',
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  factory FcAnalysisOutcome.error({
    required MethodReadiness readiness,
    ForwardChainingResult? result,
    required String errorMessage,
    DateTime? evaluatedAt,
  }) {
    return FcAnalysisOutcome(
      status: FcAnalysisExecutionStatus.error,
      readiness: readiness,
      result: result,
      errorMessage: errorMessage,
      evaluatedAt: evaluatedAt ?? DateTime.now(),
    );
  }

  final FcAnalysisExecutionStatus status;
  final MethodReadiness readiness;
  final ForwardChainingResult? result;
  final String? conditionSummary;
  final List<String> conditionBullets;
  final Map<String, RecommendationGuidance> recommendationGuidances;
  final String? errorMessage;
  final DateTime evaluatedAt;

  bool get isSuccess => status == FcAnalysisExecutionStatus.success;
}
