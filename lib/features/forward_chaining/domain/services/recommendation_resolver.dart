import '../entities/fc_models.dart';

/// Maps satisfied `GOAL_*` working-memory facts to active, deduplicated,
/// priority-ordered [ResolvedRecommendation] entries with rule provenance.
class RecommendationResolver {
  const RecommendationResolver();

  List<ResolvedRecommendation> resolve({
    required KnowledgeBase knowledgeBase,
    required Set<String> workingMemory,
    required Map<String, List<String>> ruleByConclusionFact,
  }) {
    final activeRecs =
        knowledgeBase.recommendations
            .where(
              (r) => r.isActive && workingMemory.contains(r.triggerFactCode),
            )
            .toList()
          ..sort((a, b) => a.priorityOrder.compareTo(b.priorityOrder));

    final seenCodes = <String>{};
    final resolved = <ResolvedRecommendation>[];

    for (final rec in activeRecs) {
      if (!seenCodes.add(rec.code)) continue;
      final triggeredBy =
          ruleByConclusionFact[rec.triggerFactCode] ?? const <String>[];
      resolved.add(
        ResolvedRecommendation(
          recommendation: rec,
          triggeredByRuleCodes: List.unmodifiable(triggeredBy),
          supportingFactCodes: List.unmodifiable([rec.triggerFactCode]),
        ),
      );
    }

    return List.unmodifiable(resolved);
  }
}
