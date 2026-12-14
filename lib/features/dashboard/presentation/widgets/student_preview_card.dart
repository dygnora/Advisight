import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Preview card for a student flagged by Fuzzy Tsukamoto as needing priority
/// advisor follow-up.
class StudentPreviewCard extends StatelessWidget {
  const StudentPreviewCard({super.key, required this.preview, this.onTap});

  final StudentAttentionPreview preview;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final student = preview.profile;

    return Card(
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
                      student.fullName.isNotEmpty
                          ? student.fullName[0].toUpperCase()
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
                          student.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${student.studyProgramName} • Angkatan ${student.cohortYear} • NIM ${student.nim}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PriorityBadge(
                    category: preview.priorityCategory,
                    score: preview.fuzzyScore,
                  ),
                  if (preview.urgencyFrame != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        preview.urgencyFrame!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  _MetricChip(
                    label: 'IPK',
                    value: AppFormatters.formatGpa(student.gpa),
                  ),
                  _MetricChip(
                    label: 'Kehadiran',
                    value: AppFormatters.formatAttendance(
                      student.attendanceAverage,
                    ),
                  ),
                  _MetricChip(
                    label: 'Self-Efficacy',
                    value: AppFormatters.formatSelfEfficacy(
                      student.selfEfficacyScore,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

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
