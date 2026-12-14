import 'package:flutter/material.dart';

import '../../features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../theme/advisight_colors.dart';
import 'status_badge.dart';

/// Accessible priority indicator badge pairing color, icon, and explicit text
/// so priority is never communicated through color alone.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({
    super.key,
    required this.category,
    this.score,
    this.compact = false,
  });

  final PriorityCategory? category;
  final double? score;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.advisightColors;

    final (label, color, icon) = switch (category) {
      PriorityCategory.high => (
        compact ? 'Prioritas Tinggi' : 'Prioritas Tinggi (Fuzzy)',
        colors.priorityHigh,
        Icons.priority_high_rounded,
      ),
      PriorityCategory.medium => (
        compact ? 'Prioritas Sedang' : 'Prioritas Sedang (Fuzzy)',
        colors.priorityMedium,
        Icons.trending_up_rounded,
      ),
      PriorityCategory.low => (
        compact ? 'Prioritas Rendah' : 'Prioritas Rendah (Fuzzy)',
        colors.priorityLow,
        Icons.check_circle_outline_rounded,
      ),
      null => (
        'Belum Dianalisis',
        colors.incompleteWarning,
        Icons.pending_outlined,
      ),
    };

    final displayLabel = score != null
        ? '$label • ${score!.toStringAsFixed(1)}'
        : label;

    return StatusBadge(label: displayLabel, color: color, icon: icon);
  }
}
