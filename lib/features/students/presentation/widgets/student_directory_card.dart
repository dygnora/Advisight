import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/services/student_directory_filter_service.dart';

/// Clean, scannable student directory card displaying identity, contextual
/// muted mentoring status, concise academic indicators, and completeness state
/// without technical algorithm jargon.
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

    final hasIncomplete =
        priority.status == StudentPriorityStatus.incompleteData ||
        !readiness.isBothReady;
    final statusVisual = StudentStatusColorMapper.fromPriority(
      category: priority.status == StudentPriorityStatus.evaluated
          ? priority.priorityCategory
          : null,
      brightness: theme.brightness,
      hasIncompleteData:
          priority.status == StudentPriorityStatus.incompleteData,
      evaluationFailed:
          priority.status == StudentPriorityStatus.evaluationFailed,
    );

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
      label:
          'Buka detail mahasiswa ${profile.fullName}, NIM ${profile.nim}, status ${statusVisual.label}',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: statusVisual.accentColor, width: 4),
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: statusVisual.softBackground,
                      child: Text(
                        profile.fullName.isNotEmpty
                            ? profile.fullName[0].toUpperCase()
                            : 'M',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: statusVisual.foregroundColor,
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
                    _buildPrimaryStatusBadge(priority),
                    if (!readiness.isBothReady)
                      StatusBadge(
                        label: readiness.overallLabel,
                        color: colors.brandSecondary,
                        backgroundColor: colors.surfaceSubtle,
                        borderColor: colors.cardBorder,
                        icon: Icons.info_outline_rounded,
                      )
                    else if (!hasIncomplete)
                      StatusBadge(
                        label: readiness.overallLabel,
                        color: colors.brandSecondary,
                        backgroundColor: colors.surfaceSubtle,
                        borderColor: colors.cardBorder,
                        icon: Icons.verified_outlined,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _InlineMetric(
                      label: 'IPK',
                      value: AppFormatters.formatGpa(profile.gpa),
                    ),
                    _InlineMetric(
                      label: 'Kehadiran',
                      value: AppFormatters.formatAttendance(
                        profile.attendanceAverage,
                      ),
                    ),
                    _InlineMetric(
                      label: 'Keyakinan Diri',
                      value: AppFormatters.formatSelfEfficacy(
                        profile.selfEfficacyScore,
                      ),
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

  Widget _buildPrimaryStatusBadge(StudentPrioritySnapshot priority) {
    return switch (priority.status) {
      StudentPriorityStatus.evaluated => PriorityBadge(
        category: priority.priorityCategory,
        score: priority.finalScore,
        compact: true,
      ),
      StudentPriorityStatus.notAnalyzed => const PriorityBadge(
        category: null,
        compact: true,
      ),
      StudentPriorityStatus.incompleteData => const PriorityBadge(
        category: null,
        compact: true,
        hasIncompleteData: true,
      ),
      StudentPriorityStatus.evaluationFailed => const PriorityBadge(
        category: null,
        compact: true,
        evaluationFailed: true,
      ),
    };
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RichText(
      text: TextSpan(
        style: theme.textTheme.bodySmall,
        children: [
          TextSpan(
            text: '$label: ',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
