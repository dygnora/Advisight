import 'package:flutter/material.dart';

import '../../features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../theme/student_status_colors.dart';
import 'status_badge.dart';

/// Accessible contextual student status badge pairing muted color, icon, and
/// PA-friendly text label so status is never communicated by color alone.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({
    super.key,
    required this.category,
    this.score,
    this.compact = false,
    this.hasIncompleteData = false,
    this.evaluationFailed = false,
  });

  final PriorityCategory? category;
  final double? score;
  final bool compact;
  final bool hasIncompleteData;
  final bool evaluationFailed;

  @override
  Widget build(BuildContext context) {
    final visual = StudentStatusColorMapper.fromPriority(
      category: category,
      brightness: Theme.of(context).brightness,
      hasIncompleteData: hasIncompleteData,
      evaluationFailed: evaluationFailed,
    );

    final baseLabel = compact ? visual.shortLabel : visual.label;
    final displayLabel = score != null && visual.isEvaluated
        ? '$baseLabel • ${score!.toStringAsFixed(1)}'
        : baseLabel;

    return StatusBadge(
      label: displayLabel,
      color: visual.foregroundColor,
      backgroundColor: visual.softBackground,
      borderColor: visual.borderColor,
      icon: visual.icon,
    );
  }
}
