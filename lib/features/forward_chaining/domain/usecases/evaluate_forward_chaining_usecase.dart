import '../../../students/domain/entities/student_academic_profile.dart';
import '../config/default_knowledge_base.dart';
import '../config/fact_threshold_config.dart';
import '../engine/forward_chaining_engine.dart';
import '../entities/fc_models.dart';
import '../services/recommendation_presentation_helper.dart';

/// Executes Forward Chaining evaluation for a [StudentAcademicProfile] only when
/// `profile.readiness.fcReadiness` confirms all required inputs are complete
/// and valid.
///
/// Missing metrics are never coerced to zero and `R17`–`R21` are excluded via
/// `DefaultKnowledgeBase.simulationDraft` v1.0.
class EvaluateForwardChainingUseCase {
  EvaluateForwardChainingUseCase({
    ForwardChainingEngine? engine,
    KnowledgeBase? knowledgeBase,
    FactThresholdConfig? thresholds,
  }) : _engine = engine ?? const ForwardChainingEngine(),
       _knowledgeBase = knowledgeBase ?? DefaultKnowledgeBase.simulationDraft,
       _thresholds = thresholds ?? FactThresholdConfig.simulationDraft;

  final ForwardChainingEngine _engine;
  final KnowledgeBase _knowledgeBase;
  final FactThresholdConfig _thresholds;

  FcAnalysisOutcome call(
    StudentAcademicProfile profile, {
    KnowledgeBase? overrideKnowledgeBase,
    FactThresholdConfig? overrideThresholds,
    DateTime? evaluatedAt,
  }) {
    final readiness = profile.readiness.fcReadiness;
    if (!readiness.isReady) {
      return FcAnalysisOutcome.incomplete(
        readiness: readiness,
        evaluatedAt: evaluatedAt,
      );
    }

    final gpa = profile.gpa;
    final attendance = profile.attendanceAverage;
    final selfEfficacy = profile.selfEfficacyScore;

    if (gpa == null || attendance == null || selfEfficacy == null) {
      return FcAnalysisOutcome.incomplete(
        readiness: readiness,
        evaluatedAt: evaluatedAt,
      );
    }

    final result = _engine.evaluateInput(
      AcademicInput(
        gpa: gpa,
        attendance: attendance,
        selfEfficacy: selfEfficacy,
      ),
      knowledgeBase: overrideKnowledgeBase ?? _knowledgeBase,
      thresholds: overrideThresholds ?? _thresholds,
    );

    if (result.status == InferenceStatus.inferenceError) {
      return FcAnalysisOutcome.error(
        readiness: readiness,
        result: result,
        errorMessage:
            result.errorMessage ??
            'Terjadi kesalahan saat memproses inferensi Forward Chaining.',
        evaluatedAt: evaluatedAt,
      );
    }

    final summary = RecommendationPresentationHelper.buildConditionSummary(
      result,
    );
    final bullets = RecommendationPresentationHelper.buildPlainConditionBullets(
      result,
    );

    if (result.status == InferenceStatus.noMatchingRule) {
      return FcAnalysisOutcome.noMatchingRule(
        readiness: readiness,
        result: result,
        conditionSummary: summary,
        conditionBullets: bullets,
        evaluatedAt: evaluatedAt,
      );
    }

    final guidances = <String, RecommendationGuidance>{};
    for (final resolved in result.recommendations) {
      guidances[resolved.recommendation.code] =
          RecommendationPresentationHelper.guidanceFor(resolved);
    }

    return FcAnalysisOutcome.success(
      readiness: readiness,
      result: result,
      conditionSummary: summary,
      conditionBullets: bullets,
      recommendationGuidances: guidances,
      evaluatedAt: evaluatedAt,
    );
  }
}
