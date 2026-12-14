import '../config/default_knowledge_base.dart';
import '../config/fact_threshold_config.dart';
import '../entities/fc_models.dart';
import '../services/recommendation_resolver.dart';
import 'rule_evaluator.dart';

/// Pure Dart data-driven Forward Chaining inference engine ported faithfully
/// from AkademikFC.
///
/// Starts from initial symbolic facts in Working Memory, iteratively fires the
/// highest-priority active unfired rule whose `AND` conditions are satisfied
/// (refractoriness prevents duplicate firing and cyclic infinite loops), and
/// restarts the priority scan until reaching a fixed point.
class ForwardChainingEngine {
  const ForwardChainingEngine({
    this.maxIterations = 100,
    this.ruleEvaluator = const RuleEvaluator(),
    this.recommendationResolver = const RecommendationResolver(),
  });

  final int maxIterations;
  final RuleEvaluator ruleEvaluator;
  final RecommendationResolver recommendationResolver;

  /// Evaluates numerical [AcademicInput] end-to-end: validates bounds, extracts
  /// initial facts, runs Forward Chaining, and resolves deduplicated
  /// recommendations.
  ForwardChainingResult evaluateInput(
    AcademicInput input, {
    KnowledgeBase? knowledgeBase,
    FactThresholdConfig? thresholds,
  }) {
    final kb = knowledgeBase ?? DefaultKnowledgeBase.simulationDraft;
    try {
      final extractor = FactExtractor(
        thresholds: thresholds ?? FactThresholdConfig.simulationDraft,
      );
      final initialFacts = extractor.extractInitialFacts(input);
      return evaluateFacts(initialFacts, knowledgeBase: kb);
    } catch (e) {
      return ForwardChainingResult(
        status: InferenceStatus.inferenceError,
        kbVersion: kb.version,
        initialFacts: const [],
        derivedFacts: const [],
        finalWorkingMemory: const [],
        iterations: const [],
        recommendations: const [],
        errorMessage: e.toString(),
      );
    }
  }

  /// Runs Forward Chaining directly from a list of initial fact codes.
  ForwardChainingResult evaluateFacts(
    List<String> initialFacts, {
    KnowledgeBase? knowledgeBase,
  }) {
    final kb = knowledgeBase ?? DefaultKnowledgeBase.simulationDraft;
    try {
      final workingMemory = <String>{};
      final orderedWorkingMemory = <String>[];
      for (final fact in initialFacts) {
        if (workingMemory.add(fact)) {
          orderedWorkingMemory.add(fact);
        }
      }

      final sortedRules = ruleEvaluator.prepareActiveRules(kb.rules);
      final firedRuleCodes = <String>{};
      final derivedFacts = <String>[];
      final iterations = <InferenceIteration>[];
      final ruleByConclusionFact = <String, List<String>>{};

      var iterationCount = 0;

      while (iterationCount < maxIterations) {
        final nextRule = ruleEvaluator.selectNextFireableRule(
          sortedRules: sortedRules,
          firedRuleCodes: firedRuleCodes,
          workingMemory: workingMemory,
        );
        if (nextRule == null) break;

        firedRuleCodes.add(nextRule.code);
        iterationCount++;

        final newlyProduced = <String>[];
        for (final conclusion in nextRule.conclusions) {
          ruleByConclusionFact
              .putIfAbsent(conclusion, () => [])
              .add(nextRule.code);
          if (workingMemory.add(conclusion)) {
            orderedWorkingMemory.add(conclusion);
            derivedFacts.add(conclusion);
            newlyProduced.add(conclusion);
          }
        }

        iterations.add(
          InferenceIteration(
            iterationNumber: iterationCount,
            firedRuleCode: nextRule.code,
            firedRuleName: nextRule.name,
            matchedConditions: List.unmodifiable(nextRule.conditions),
            producedFacts: List.unmodifiable(newlyProduced),
            workingMemorySnapshot: List.unmodifiable(orderedWorkingMemory),
          ),
        );
      }

      final resolved = recommendationResolver.resolve(
        knowledgeBase: kb,
        workingMemory: workingMemory,
        ruleByConclusionFact: ruleByConclusionFact,
      );

      final status = resolved.isEmpty
          ? InferenceStatus.noMatchingRule
          : InferenceStatus.complete;

      return ForwardChainingResult(
        status: status,
        kbVersion: kb.version,
        initialFacts: List.unmodifiable(initialFacts),
        derivedFacts: List.unmodifiable(derivedFacts),
        finalWorkingMemory: List.unmodifiable(orderedWorkingMemory),
        iterations: List.unmodifiable(iterations),
        recommendations: resolved,
      );
    } catch (e) {
      return ForwardChainingResult(
        status: InferenceStatus.inferenceError,
        kbVersion: kb.version,
        initialFacts: List.unmodifiable(initialFacts),
        derivedFacts: const [],
        finalWorkingMemory: List.unmodifiable(initialFacts),
        iterations: const [],
        recommendations: const [],
        errorMessage: e.toString(),
      );
    }
  }
}
