/// Pure helper result for Academic Self-Efficacy scoring from TIASS items.
class SelfEfficacyComputation {
  const SelfEfficacyComputation({
    required this.averageScore,
    required this.dimensionScores,
    required this.answeredCount,
    required this.totalActiveQuestions,
  });

  /// Effective arithmetic mean on the Likert scale (e.g. 1.00–4.00), or `null`
  /// when no valid answers are available.
  final double? averageScore;
  final Map<String, double> dimensionScores;
  final int answeredCount;
  final int totalActiveQuestions;
}

/// Computes Academic Self-Efficacy score (scale 1.00–4.00) and per-dimension
/// averages identically to `computeSelfEfficacyScore` in AkademikFT & AkademikFC.
class SelfEfficacyCalculator {
  const SelfEfficacyCalculator._();

  /// Groups active questions (`is_active == true`, defaulting to `true` when null)
  /// by `instrument_id`.
  static Map<String, List<Map<String, dynamic>>>
  groupActiveQuestionsByInstrument(List<Map<String, dynamic>> questionRows) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final q in questionRows) {
      final isActive = q['is_active'] as bool? ?? true;
      if (!isActive) continue;
      final instId = q['instrument_id'] as String?;
      if (instId == null || instId.isEmpty) continue;
      grouped.putIfAbsent(instId, () => []).add(q);
    }
    return grouped;
  }

  /// Evaluates effective Self-Efficacy mean (1.00–4.00) from [activeQuestions],
  /// [answerOptions], and [answers], respecting `is_reverse_scored` and
  /// `answer_options.score_value`.
  ///
  /// Missing or null values are never coerced to zero.
  static SelfEfficacyComputation compute({
    required List<Map<String, dynamic>> activeQuestions,
    required List<Map<String, dynamic>> answerOptions,
    required List<Map<String, dynamic>> answers,
  }) {
    final filteredActive = activeQuestions
        .where((q) => q['is_active'] as bool? ?? true)
        .toList(growable: false);

    if (filteredActive.isEmpty || answerOptions.isEmpty) {
      return SelfEfficacyComputation(
        averageScore: null,
        dimensionScores: const {},
        answeredCount: 0,
        totalActiveQuestions: filteredActive.length,
      );
    }

    final optionScoreById = <String, double>{};
    var minScore = double.infinity;
    var maxScore = double.negativeInfinity;

    for (final opt in answerOptions) {
      final id = opt['id'];
      final rawScore = opt['score_value'];
      if (id is! String || rawScore is! num) continue;
      final score = rawScore.toDouble();
      if (!score.isFinite) continue;
      optionScoreById[id] = score;
      if (score < minScore) minScore = score;
      if (score > maxScore) maxScore = score;
    }

    if (optionScoreById.isEmpty) {
      return SelfEfficacyComputation(
        averageScore: null,
        dimensionScores: const {},
        answeredCount: 0,
        totalActiveQuestions: filteredActive.length,
      );
    }

    final answerOptionByQuestionId = <String, String>{};
    for (final ans in answers) {
      final qId = ans['question_id'];
      final oId = ans['answer_option_id'];
      if (qId is String && oId is String) {
        answerOptionByQuestionId[qId] = oId;
      }
    }

    var totalScore = 0.0;
    var answeredCount = 0;
    final dimSums = <String, double>{};
    final dimCounts = <String, int>{};

    for (final q in filteredActive) {
      final qId = q['id'];
      if (qId is! String) continue;
      final isReverse = q['is_reverse_scored'] as bool? ?? false;
      final dimension = (q['dimension'] as String?)?.trim();
      final selectedOptId = answerOptionByQuestionId[qId];
      final rawScore = selectedOptId != null
          ? optionScoreById[selectedOptId]
          : null;

      if (rawScore != null) {
        final effective = isReverse
            ? (maxScore + minScore) - rawScore
            : rawScore;
        totalScore += effective;
        answeredCount++;

        if (dimension != null && dimension.isNotEmpty) {
          dimSums[dimension] = (dimSums[dimension] ?? 0.0) + effective;
          dimCounts[dimension] = (dimCounts[dimension] ?? 0) + 1;
        }
      }
    }

    final dimAverages = <String, double>{};
    for (final entry in dimSums.entries) {
      final count = dimCounts[entry.key] ?? 0;
      if (count > 0) {
        dimAverages[entry.key] = entry.value / count;
      }
    }

    final average = answeredCount > 0 ? totalScore / answeredCount : null;

    return SelfEfficacyComputation(
      averageScore: average,
      dimensionScores: Map.unmodifiable(dimAverages),
      answeredCount: answeredCount,
      totalActiveQuestions: filteredActive.length,
    );
  }
}
