import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays the two independent analytical perspectives (Fuzzy Tsukamoto and
/// Forward Chaining) alongside the [IntegratedSummaryBuilder] conclusion.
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

    final fuzzyBox = _buildFuzzyPerspectiveBox(theme, colors);
    final fcBox = _buildFcPerspectiveBox(theme, colors);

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
                  Expanded(child: fuzzyBox),
                  const SizedBox(width: 12),
                  Expanded(child: fcBox),
                ],
              )
            else ...[
              fuzzyBox,
              const SizedBox(height: 12),
              fcBox,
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
                  color: colors.incompleteWarning.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: colors.incompleteWarning.withValues(alpha: 0.30),
                  ),
                ),
                child: Text(
                  'Arahan: Periksa dan lengkapi data IPK, absensi, atau Self Assessment mahasiswa di AkademikQ sebelum menjalankan evaluasi ulang.',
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

  Widget _buildFuzzyPerspectiveBox(ThemeData theme, AdvisightColors colors) {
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
            'Perspektif Fuzzy Tsukamoto',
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
            _MethodUnavailableBadge(status: exec.status, colors: colors),
            const SizedBox(height: 8),
            Text(fuzzy.explanation, style: theme.textTheme.bodySmall),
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

  Widget _buildFcPerspectiveBox(ThemeData theme, AdvisightColors colors) {
    final fc = report.summary.fcPerspective;
    final exec = report.fcExecution;
    final fcResult = exec.outcome?.result;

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
            'Perspektif Forward Chaining',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.brandSecondary,
            ),
          ),
          const SizedBox(height: 8),
          if (fc.isAvailable && fcResult != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: '${fcResult.firedRuleCodes.length} Rule Aktif',
                  color: colors.brandPrimary,
                ),
                StatusBadge(
                  label: '${fc.derivedIndications.length} Indikasi',
                  color: colors.brandSecondary,
                ),
                StatusBadge(
                  label: '${fc.recommendations.length} Rekomendasi',
                  color: colors.brandAccent,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(fc.explanation, style: theme.textTheme.bodySmall),
          ] else ...[
            _MethodUnavailableBadge(status: exec.status, colors: colors),
            const SizedBox(height: 8),
            Text(fc.explanation, style: theme.textTheme.bodySmall),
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
  const _MethodUnavailableBadge({required this.status, required this.colors});

  final MethodAnalysisStatus status;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      MethodAnalysisStatus.notReady => (
        'Data Belum Siap',
        colors.incompleteWarning,
        Icons.hourglass_bottom_rounded,
      ),
      MethodAnalysisStatus.noResult => (
        'Tidak Ada Rule Terpenuhi',
        colors.brandPrimary,
        Icons.rule_outlined,
      ),
      MethodAnalysisStatus.failed => (
        'Gagal Diproses',
        colors.priorityHigh,
        Icons.error_outline_rounded,
      ),
      MethodAnalysisStatus.success => (
        'Tersedia',
        colors.priorityLow,
        Icons.check_circle_outline_rounded,
      ),
    };

    return StatusBadge(label: label, color: color, icon: icon);
  }
}
