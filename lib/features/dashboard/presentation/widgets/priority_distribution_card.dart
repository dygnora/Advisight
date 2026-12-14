import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Visualizes Fuzzy Tsukamoto mentoring priority distribution with explicit
/// differentiation between `noStudents`, `incompleteDataOnly`, `notAnalyzedYet`,
/// `partial`, and `available` states.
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
                      'Distribusi Prioritas (Fuzzy Tsukamoto)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kategori Tinggi, Sedang, dan Rendah bersumber secara '
                      'eksklusif dari perhitungan Fuzzy Tsukamoto.',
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
                            : const Icon(Icons.calculate_outlined, size: 18),
                        label: Text(
                          summary.isCalculatingPriorities
                              ? 'Menghitung...'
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
                color: colors.priorityHigh,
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
                      summary.aggregationLimitationNote,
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
              'IPK, absensi, dan Self Assessment lengkap sehingga prioritas '
              'Fuzzy belum dapat dihitung.',
          actionLabel: 'Tinjau Daftar Mahasiswa',
          onAction: onOpenStudents,
        );

      case DashboardPriorityAvailability.notAnalyzedYet:
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(
                label: 'Belum Dianalisis',
                color: colors.incompleteWarning,
                icon: Icons.pending_outlined,
              ),
              const SizedBox(height: 10),
              Text(
                'Terdapat ${summary.fuzzyReadyCount} mahasiswa dengan data '
                'lengkap yang siap dievaluasi. Tekan "Hitung Prioritas" untuk '
                'menampilkan distribusi Tinggi, Sedang, dan Rendah secara lokal.',
                style: theme.textTheme.bodyMedium,
              ),
              if (summary.incompleteDataCount > 0) ...[
                const SizedBox(height: 6),
                Text(
                  '${summary.incompleteDataCount} mahasiswa lainnya masih '
                  'memiliki data belum lengkap dan tidak dikategorikan sebagai '
                  'prioritas rendah.',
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
              colors: colors,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusBadge(
                  label: 'Tinggi: $high (${_pct(high, totalAnalyzed)})',
                  color: colors.priorityHigh,
                  icon: Icons.priority_high_rounded,
                ),
                StatusBadge(
                  label: 'Sedang: $med (${_pct(med, totalAnalyzed)})',
                  color: colors.priorityMedium,
                  icon: Icons.trending_up_rounded,
                ),
                StatusBadge(
                  label: 'Rendah: $low (${_pct(low, totalAnalyzed)})',
                  color: colors.priorityLow,
                  icon: Icons.check_circle_outline_rounded,
                ),
                if (summary.unanalyzedFuzzyReadyCount > 0)
                  StatusBadge(
                    label:
                        'Belum Dianalisis: ${summary.unanalyzedFuzzyReadyCount}',
                    color: colors.brandPrimary,
                    icon: Icons.pending_outlined,
                  ),
                if (summary.incompleteDataCount > 0)
                  StatusBadge(
                    label: 'Data Belum Lengkap: ${summary.incompleteDataCount}',
                    color: colors.incompleteWarning,
                    icon: Icons.warning_amber_rounded,
                  ),
                if (summary.failedFuzzyCount > 0)
                  StatusBadge(
                    label: 'Gagal Evaluasi: ${summary.failedFuzzyCount}',
                    color: colors.priorityHigh,
                    icon: Icons.error_outline_rounded,
                  ),
              ],
            ),
            if (summary.wasBatchTruncated) ...[
              const SizedBox(height: 10),
              Text(
                'Evaluasi ringkasan dibatasi maksimal ${summary.maxBatchSize} '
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
    required this.colors,
  });

  final int high;
  final int medium;
  final int low;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final total = high + medium + low;
    if (total <= 0) return const SizedBox.shrink();

    return Semantics(
      label:
          'Grafik distribusi prioritas Fuzzy: Tinggi $high, Sedang $medium, Rendah $low',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: 14,
          child: Row(
            children: [
              if (high > 0)
                Expanded(
                  flex: high,
                  child: Container(color: colors.priorityHigh),
                ),
              if (medium > 0)
                Expanded(
                  flex: medium,
                  child: Container(color: colors.priorityMedium),
                ),
              if (low > 0)
                Expanded(
                  flex: low,
                  child: Container(color: colors.priorityLow),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
