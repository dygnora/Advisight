import '../entities/fc_models.dart';

/// Stateless rule evaluator implementing `AND` conjunction checks and
/// ascending `priorityOrder` conflict resolution with refractoriness.
class RuleEvaluator {
  const RuleEvaluator();

  /// Returns active rules that contain at least one condition, ordered by
  /// ascending `priorityOrder`.
  List<ExpertRule> prepareActiveRules(List<ExpertRule> rules) {
    final sorted =
        rules.where((r) => r.isActive && r.conditions.isNotEmpty).toList()
          ..sort((a, b) => a.priorityOrder.compareTo(b.priorityOrder));
    return sorted;
  }

  /// Checks whether every condition in [rule] exists in [workingMemory].
  bool areConditionsSatisfied(ExpertRule rule, Set<String> workingMemory) {
    return rule.conditions.every(workingMemory.contains);
  }

  /// Selects the highest-priority unfired rule whose conditions hold in
  /// [workingMemory], returning `null` once a fixed point is reached.
  ExpertRule? selectNextFireableRule({
    required List<ExpertRule> sortedRules,
    required Set<String> firedRuleCodes,
    required Set<String> workingMemory,
  }) {
    for (final rule in sortedRules) {
      if (firedRuleCodes.contains(rule.code)) continue;
      if (areConditionsSatisfied(rule, workingMemory)) {
        return rule;
      }
    }
    return null;
  }
}
