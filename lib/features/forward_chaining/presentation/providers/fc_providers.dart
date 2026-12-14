import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../students/domain/entities/student_academic_profile.dart';
import '../../domain/config/default_knowledge_base.dart';
import '../../domain/config/fact_threshold_config.dart';
import '../../domain/engine/forward_chaining_engine.dart';
import '../../domain/engine/rule_evaluator.dart';
import '../../domain/entities/fc_models.dart';
import '../../domain/services/recommendation_resolver.dart';
import '../../domain/usecases/evaluate_forward_chaining_usecase.dart';

final fcKnowledgeBaseProvider = Provider<KnowledgeBase>((ref) {
  return DefaultKnowledgeBase.simulationDraft;
});

final fcThresholdsProvider = Provider<FactThresholdConfig>((ref) {
  return FactThresholdConfig.simulationDraft;
});

final ruleEvaluatorProvider = Provider<RuleEvaluator>((ref) {
  return const RuleEvaluator();
});

final recommendationResolverProvider = Provider<RecommendationResolver>((ref) {
  return const RecommendationResolver();
});

final forwardChainingEngineProvider = Provider<ForwardChainingEngine>((ref) {
  return ForwardChainingEngine(
    ruleEvaluator: ref.watch(ruleEvaluatorProvider),
    recommendationResolver: ref.watch(recommendationResolverProvider),
  );
});

final evaluateForwardChainingUseCaseProvider =
    Provider<EvaluateForwardChainingUseCase>((ref) {
      return EvaluateForwardChainingUseCase(
        engine: ref.watch(forwardChainingEngineProvider),
        knowledgeBase: ref.watch(fcKnowledgeBaseProvider),
        thresholds: ref.watch(fcThresholdsProvider),
      );
    });

final fcAnalysisForStudentProvider =
    Provider.family<FcAnalysisOutcome, StudentAcademicProfile>((ref, profile) {
      return ref.watch(evaluateForwardChainingUseCaseProvider).call(profile);
    });
