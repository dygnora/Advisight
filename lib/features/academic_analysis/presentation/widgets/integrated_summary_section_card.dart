import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays the two independent analytical perspectives in PA-centric language
/// (`Prioritas Pendampingan` and `Analisis Permasalahan Akademik`) alongside
/// the integrated academic conclusion.
class IntegratedSummarySectionCard extends StatelessWidget {
  const IntegratedSummarySectionCard({
    super.key,
    required this.report,
    required this.isWide,
    this.onRetryAnalysis,
  });

  final AcademicAnalysisReport report;
  final bool isWide;
  final VoidCallback? onRetryAnalysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final summary = report.summary;

    final priorityBox = _buildPriorityPerspectiveBox(theme, colors);
    final issuesBox = _buildAcademicIssuePerspectiveBox(theme, colors);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: priorityBox),
                  const SizedBox(width: 12),
                  Expanded(child: issuesBox),
                ],
              )
            else ...[
              priorityBox,
              const SizedBox(height: 12),
              issuesBox,
            ],
            const Divider(height: 24),
            Row(
              children: [
                Icon(
                  Icons.summarize_outlined,
                  size: 18,
                  color: colors.brandPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Kesimpulan Terpadu',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(summary.overallConclusion, style: theme.textTheme.bodyMedium),
            if (report.overallStatus == OverallAnalysisStatus.unavailable) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.cardBorder),
                ),
                child: Text(
                  'Arahan: Periksa dan lengkapi data IPK, absensi, atau kuesioner mahasiswa di AkademikQ sebelum menjalankan analisis ulang.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPriorityPerspectiveBox(ThemeData theme, AdvisightColors colors) {
    final fuzzy = report.summary.fuzzyPerspective;
    final exec = report.fuzzyExecution;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prioritas Pendampingan',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.brandPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (fuzzy.isAvailable) ...[
            Text(
              'Skor Prioritas: ${AppFormatters.formatScore(fuzzy.finalScore)} / 100',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            PriorityBadge(category: fuzzy.priorityCategory),
            const SizedBox(height: 8),
            Text(fuzzy.explanation, style: theme.textTheme.bodySmall),
          ] else ...[
            _MethodUnavailableBadge(
              status: exec.status,
              theme: theme,
              colors: colors,
            ),
            const SizedBox(height: 8),
            Text(
              exec.isNotReady
                  ? 'Data indikator untuk menentukan prioritas pendampingan belum lengkap.'
                  : fuzzy.explanation,
              style: theme.textTheme.bodySmall,
            ),
            if (exec.isFailed && onRetryAnalysis != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onRetryAnalysis,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Coba Analisis Lagi'),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildAcademicIssuePerspectiveBox(
    ThemeData theme,
    AdvisightColors colors,
  ) {
    final fc = report.summary.fcPerspective;
    final exec = report.fcExecution;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Analisis Permasalahan Akademik',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.brandPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (fc.isAvailable) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: '${fc.derivedIndications.length} Indikasi Kondisi',
                  color: colors.brandPrimary,
                  backgroundColor:
                      theme.cardTheme.color ?? theme.colorScheme.surface,
                  borderColor: colors.cardBorder,
                ),
                StatusBadge(
                  label: '${fc.recommendations.length} Rekomendasi Tindakan',
                  color: colors.brandSecondary,
                  backgroundColor:
                      theme.cardTheme.color ?? theme.colorScheme.surface,
                  borderColor: colors.cardBorder,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(fc.explanation, style: theme.textTheme.bodySmall),
          ] else ...[
            _MethodUnavailableBadge(
              status: exec.status,
              theme: theme,
              colors: colors,
            ),
            const SizedBox(height: 8),
            Text(
              exec.isNotReady
                  ? 'Data indikator untuk mengidentifikasi permasalahan akademik belum lengkap.'
                  : fc.explanation,
              style: theme.textTheme.bodySmall,
            ),
            if (exec.isFailed && onRetryAnalysis != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onRetryAnalysis,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Coba Analisis Lagi'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MethodUnavailableBadge extends StatelessWidget {
  const _MethodUnavailableBadge({
    required this.status,
    required this.theme,
    required this.colors,
  });

  final MethodAnalysisStatus status;
  final ThemeData theme;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final isSystemFailed = status == MethodAnalysisStatus.failed;
    final neutral = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: theme.brightness,
      hasIncompleteData: status == MethodAnalysisStatus.notReady,
      evaluationFailed: isSystemFailed,
    );

    final (label, icon) = switch (status) {
      MethodAnalysisStatus.notReady => (
        'Data Belum Siap',
        Icons.hourglass_bottom_rounded,
      ),
      MethodAnalysisStatus.noResult => (
        'Belum Ada Indikasi Khusus',
        Icons.info_outline_rounded,
      ),
      MethodAnalysisStatus.failed => (
        'Gagal Diproses',
        Icons.error_outline_rounded,
      ),
      MethodAnalysisStatus.success => (
        'Tersedia',
        Icons.check_circle_outline_rounded,
      ),
    };

    return StatusBadge(
      label: label,
      color: isSystemFailed
          ? theme.colorScheme.onErrorContainer
          : neutral.foregroundColor,
      backgroundColor: isSystemFailed
          ? theme.colorScheme.errorContainer
          : neutral.softBackground,
      borderColor: isSystemFailed
          ? theme.colorScheme.error.withValues(alpha: 0.40)
          : neutral.borderColor,
      icon: icon,
    );
  }
}
