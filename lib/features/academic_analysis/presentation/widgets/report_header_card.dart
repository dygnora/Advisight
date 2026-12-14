import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Top header card of [AcademicAnalysisReportScreen] presenting student
/// identity, analysis timestamp, overall report status (`Lengkap` / `Parsial` /
/// `Tidak Tersedia`), and navigation back to [StudentDetailScreen].
class ReportHeaderCard extends StatelessWidget {
  const ReportHeaderCard({
    super.key,
    required this.report,
    required this.onBackToDetail,
    this.onRefreshAnalysis,
  });

  final AcademicAnalysisReport report;
  final VoidCallback onBackToDetail;
  final VoidCallback? onRefreshAnalysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final student = report.student;

    final (
      statusLabel,
      statusColor,
      statusIcon,
    ) = switch (report.overallStatus) {
      OverallAnalysisStatus.complete => (
        'Lengkap',
        colors.priorityLow,
        Icons.verified_outlined,
      ),
      OverallAnalysisStatus.partial => (
        'Parsial',
        colors.incompleteWarning,
        Icons.tune_rounded,
      ),
      OverallAnalysisStatus.unavailable => (
        'Tidak Tersedia',
        colors.priorityHigh,
        Icons.hourglass_empty_rounded,
      ),
    };

    final metaParts = <String>[
      if (student.studyProgramName.trim().isNotEmpty &&
          student.studyProgramName != '-')
        student.studyProgramName,
      if (student.concentrationName.trim().isNotEmpty &&
          student.concentrationName != '-')
        student.concentrationName,
      'Angkatan ${student.cohortYear}',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: 'Status Analisis: $statusLabel',
                  color: statusColor,
                  icon: statusIcon,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppFormatters.formatDateTime(report.analyzedAt),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Laporan Analisis Akademik',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.brandPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              student.fullName,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'NIM ${student.nim} • ${metaParts.join(' • ')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: onBackToDetail,
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Kembali ke Detail Mahasiswa'),
                ),
                if (onRefreshAnalysis != null)
                  FilledButton.tonalIcon(
                    onPressed: onRefreshAnalysis,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Perbarui Analisis'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
