import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Visualizes mentoring priority distribution using contextual muted colors
/// (`Aman`, `Perlu Diperhatikan`, `Prioritas Tinggi`) without exposing
/// algorithmic terminology in the primary advisor view.
class PriorityDistributionCard extends StatelessWidget {
  const PriorityDistributionCard({
    super.key,
    required this.summary,
    required this.onComputePriorities,
    required this.onOpenStudents,
    this.batchErrorMessage,
  });

  final DashboardSummary summary;
  final VoidCallback onComputePriorities;
  final VoidCallback onOpenStudents;
  final String? batchErrorMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final canShowAction =
                    summary.fuzzyReadyCount > 0 &&
                    summary.unanalyzedFuzzyReadyCount > 0;
                final isCompact = constraints.maxWidth < 460;
                final headerText = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Distribusi Kebutuhan Pendampingan',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ringkasan kondisi mahasiswa yang siap dianalisis berdasarkan tingkat kebutuhan pendampingan.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
                final actionButton = canShowAction
                    ? FilledButton.tonalIcon(
                        onPressed: summary.isCalculatingPriorities
                            ? null
                            : onComputePriorities,
                        icon: summary.isCalculatingPriorities
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: Text(
                          summary.isCalculatingPriorities
                              ? 'Menganalisis...'
                              : 'Hitung Prioritas',
                        ),
                      )
                    : null;

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headerText,
                      if (actionButton != null) ...[
                        const SizedBox(height: 12),
                        actionButton,
                      ],
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: headerText),
                    if (actionButton != null) ...[
                      const SizedBox(width: 12),
                      actionButton,
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            _buildBody(context, theme, colors),
            if (batchErrorMessage != null && batchErrorMessage!.isNotEmpty) ...[
              const SizedBox(height: 12),
              StatusBadge(
                label: batchErrorMessage!,
                color: theme.colorScheme.onErrorContainer,
                backgroundColor: theme.colorScheme.errorContainer,
                borderColor: theme.colorScheme.error.withValues(alpha: 0.40),
                icon: Icons.error_outline_rounded,
              ),
            ],
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary.incompleteDataCount > 0
                          ? 'Mahasiswa dengan data akademik belum lengkap tidak dihitung ke dalam kelompok Aman.'
                          : 'Ringkasan ini disusun dari data akademik terbaru setiap mahasiswa.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    AdvisightColors colors,
  ) {
    final brightness = theme.brightness;
    final highVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.high,
      brightness: brightness,
    );
    final medVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.medium,
      brightness: brightness,
    );
    final lowVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.low,
      brightness: brightness,
    );
    final neutralVis = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: brightness,
      hasIncompleteData: true,
    );

    switch (summary.priorityAvailability) {
      case DashboardPriorityAvailability.noStudents:
        return const EmptyStateView(
          icon: Icons.groups_outlined,
          title: 'Belum Ada Data Mahasiswa',
          subtitle:
              'Belum terdapat responden mahasiswa pada sumber data saat ini.',
        );

      case DashboardPriorityAvailability.incompleteDataOnly:
        return EmptyStateView(
          icon: Icons.hourglass_bottom_rounded,
          title: 'Menunggu Kelengkapan Data Akademik',
          subtitle:
              'Seluruh ${summary.totalStudents} mahasiswa belum memiliki data '
              'IPK, absensi, dan kuesioner lengkap sehingga status pendampingan belum dapat ditentukan.',
          actionLabel: 'Tinjau Daftar Mahasiswa',
          onAction: onOpenStudents,
        );

      case DashboardPriorityAvailability.notAnalyzedYet:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(
                label: 'Belum Dianalisis',
                color: neutralVis.foregroundColor,
                backgroundColor: neutralVis.softBackground,
                borderColor: neutralVis.borderColor,
                icon: neutralVis.icon,
              ),
              const SizedBox(height: 10),
              Text(
                'Terdapat ${summary.fuzzyReadyCount} mahasiswa dengan data '
                'lengkap yang siap dianalisis. Tekan "Hitung Prioritas" untuk '
                'memetakan mahasiswa yang memerlukan pendampingan.',
                style: theme.textTheme.bodyMedium,
              ),
              if (summary.incompleteDataCount > 0) ...[
                const SizedBox(height: 6),
                Text(
                  '${summary.incompleteDataCount} mahasiswa lainnya masih '
                  'memiliki data belum lengkap dan ditandai netral.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        );

      case DashboardPriorityAvailability.partial:
      case DashboardPriorityAvailability.available:
        final high = summary.highPriorityCount ?? 0;
        final med = summary.mediumPriorityCount ?? 0;
        final low = summary.lowPriorityCount ?? 0;
        final totalAnalyzed = summary.analyzedFuzzyCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PrioritySegmentedBar(
              high: high,
              medium: med,
              low: low,
              highColor: highVis.accentColor,
              mediumColor: medVis.accentColor,
              lowColor: lowVis.accentColor,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusBadge(
                  label:
                      'Prioritas Tinggi: $high (${_pct(high, totalAnalyzed)})',
                  color: highVis.foregroundColor,
                  backgroundColor: highVis.softBackground,
                  borderColor: highVis.borderColor,
                  icon: highVis.icon,
                ),
                StatusBadge(
                  label:
                      'Perlu Diperhatikan: $med (${_pct(med, totalAnalyzed)})',
                  color: medVis.foregroundColor,
                  backgroundColor: medVis.softBackground,
                  borderColor: medVis.borderColor,
                  icon: medVis.icon,
                ),
                StatusBadge(
                  label: 'Aman: $low (${_pct(low, totalAnalyzed)})',
                  color: lowVis.foregroundColor,
                  backgroundColor: lowVis.softBackground,
                  borderColor: lowVis.borderColor,
                  icon: lowVis.icon,
                ),
                if (summary.unanalyzedFuzzyReadyCount > 0)
                  StatusBadge(
                    label:
                        'Belum Dianalisis: ${summary.unanalyzedFuzzyReadyCount}',
                    color: colors.brandPrimary,
                    backgroundColor: colors.surfaceSubtle,
                    borderColor: colors.cardBorder,
                    icon: Icons.pending_outlined,
                  ),
                if (summary.incompleteDataCount > 0)
                  StatusBadge(
                    label: 'Data Belum Lengkap: ${summary.incompleteDataCount}',
                    color: neutralVis.foregroundColor,
                    backgroundColor: neutralVis.softBackground,
                    borderColor: neutralVis.borderColor,
                    icon: neutralVis.icon,
                  ),
                if (summary.failedFuzzyCount > 0)
                  StatusBadge(
                    label:
                        'Belum Dapat Dianalisis: ${summary.failedFuzzyCount}',
                    color: neutralVis.foregroundColor,
                    backgroundColor: neutralVis.softBackground,
                    borderColor: neutralVis.borderColor,
                    icon: Icons.error_outline_rounded,
                  ),
              ],
            ),
            if (summary.wasBatchTruncated) ...[
              const SizedBox(height: 10),
              Text(
                'Analisis ringkasan dibatasi maksimal ${summary.maxBatchSize} '
                'mahasiswa per sesi agar dashboard tetap responsif.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        );
    }
  }

  String _pct(int part, int total) {
    if (total <= 0) return '0%';
    return '${((part / total) * 100).round()}%';
  }
}

class _PrioritySegmentedBar extends StatelessWidget {
  const _PrioritySegmentedBar({
    required this.high,
    required this.medium,
    required this.low,
    required this.highColor,
    required this.mediumColor,
    required this.lowColor,
  });

  final int high;
  final int medium;
  final int low;
  final Color highColor;
  final Color mediumColor;
  final Color lowColor;

  @override
  Widget build(BuildContext context) {
    final total = high + medium + low;
    if (total <= 0) return const SizedBox.shrink();

    return Semantics(
      label:
          'Grafik distribusi status pendampingan: Prioritas Tinggi $high, Perlu Diperhatikan $medium, Aman $low',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: 12,
          child: Row(
            children: [
              if (high > 0)
                Expanded(
                  flex: high,
                  child: Container(color: highColor),
                ),
              if (medium > 0)
                Expanded(
                  flex: medium,
                  child: Container(color: mediumColor),
                ),
              if (low > 0)
                Expanded(
                  flex: low,
                  child: Container(color: lowColor),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
