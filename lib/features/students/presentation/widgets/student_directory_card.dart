import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/data_completeness.dart';
import '../../domain/services/student_directory_filter_service.dart';

/// Scannable student directory card presenting identity, academic context,
/// completeness status, independent Fuzzy/FC readiness, and optional Fuzzy
/// priority state without auto-running inference.
class StudentDirectoryCard extends StatelessWidget {
  const StudentDirectoryCard({
    super.key,
    required this.entry,
    required this.onTap,
  });

  final StudentDirectoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final profile = entry.profile;
    final readiness = profile.readiness;
    final priority = entry.priority;

    final completenessColor = readiness.isBothReady
        ? colors.priorityLow
        : (readiness.isPartialReady
              ? colors.brandSecondary
              : colors.incompleteWarning);

    final subtitleParts = <String>[
      if (profile.studyProgramName.trim().isNotEmpty &&
          profile.studyProgramName != '-')
        profile.studyProgramName,
      if (profile.concentrationName.trim().isNotEmpty &&
          profile.concentrationName != '-')
        profile.concentrationName,
      'Angkatan ${profile.cohortYear}',
    ];

    return Semantics(
      button: true,
      label: 'Buka detail mahasiswa ${profile.fullName}, NIM ${profile.nim}',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: colors.brandPrimary.withValues(
                        alpha: 0.12,
                      ),
                      child: Text(
                        profile.fullName.isNotEmpty
                            ? profile.fullName[0].toUpperCase()
                            : 'M',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: colors.brandPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'NIM ${profile.nim}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  subtitleParts.join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusBadge(
                      label: readiness.overallLabel,
                      color: completenessColor,
                      icon: readiness.isBothReady
                          ? Icons.verified_outlined
                          : Icons.hourglass_bottom_rounded,
                    ),
                    _buildPriorityIndicator(colors, priority),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _ReadinessChip(
                      methodLabel: 'Fuzzy',
                      readiness: readiness.fuzzyReadiness,
                      colors: colors,
                    ),
                    _ReadinessChip(
                      methodLabel: 'Forward Chaining',
                      readiness: readiness.fcReadiness,
                      colors: colors,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPriorityIndicator(
    AdvisightColors colors,
    StudentPrioritySnapshot priority,
  ) {
    return switch (priority.status) {
      StudentPriorityStatus.evaluated => PriorityBadge(
        category: priority.priorityCategory,
        score: priority.finalScore,
        compact: true,
      ),
      StudentPriorityStatus.notAnalyzed => StatusBadge(
        label: 'Belum Dianalisis',
        color: colors.brandPrimary,
        icon: Icons.pending_outlined,
      ),
      StudentPriorityStatus.incompleteData => StatusBadge(
        label: 'Prioritas Menunggu Data',
        color: colors.incompleteWarning,
        icon: Icons.schedule_outlined,
      ),
      StudentPriorityStatus.evaluationFailed => StatusBadge(
        label: 'Evaluasi Gagal',
        color: colors.priorityHigh,
        icon: Icons.error_outline_rounded,
      ),
    };
  }
}

class _ReadinessChip extends StatelessWidget {
  const _ReadinessChip({
    required this.methodLabel,
    required this.readiness,
    required this.colors,
  });

  final String methodLabel;
  final MethodReadiness readiness;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final color = readiness.isReady
        ? colors.brandSecondary
        : colors.incompleteWarning;
    final statusText = readiness.isReady ? 'Siap' : 'Belum Siap';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            readiness.isReady
                ? Icons.check_circle_outline_rounded
                : Icons.info_outline_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '$methodLabel: $statusText',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
