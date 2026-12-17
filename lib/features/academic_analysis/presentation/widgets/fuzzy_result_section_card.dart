import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays PA-centric mentoring priority assessment, contextual band gauge,
/// contributing academic factors, and practical follow-up guidance while
/// keeping internal fuzzy math/defuzzification details out of the main UI.
class FuzzyResultSectionCard extends StatelessWidget {
  const FuzzyResultSectionCard({
    super.key,
    required this.execution,
    this.onRetryAnalysis,
  });

  final MethodExecutionOverview<FuzzyAnalysisOutcome> execution;
  final VoidCallback? onRetryAnalysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final outcome = execution.outcome;
    final result = outcome?.result;
    final guidance = outcome?.guidance;
    final neutralVisual = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: theme.brightness,
      hasIncompleteData: execution.isNotReady,
      evaluationFailed: execution.isFailed || execution.isNoResult,
    );

    if (execution.isNotReady) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Data Belum Siap',
        badgeColor: neutralVisual.foregroundColor,
        badgeBg: neutralVisual.softBackground,
        badgeBorder: neutralVisual.borderColor,
        badgeIcon: Icons.hourglass_bottom_rounded,
        title: 'Prioritas Pendampingan Belum Dapat Ditentukan',
        message: 'Indikator IPK, kehadiran, atau keyakinan diri belajar belum lengkap untuk menilai prioritas pendampingan.',
        issues: execution.readiness.issues,
      );
    }

    if (execution.isNoResult) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Belum Dapat Dianalisis',
        badgeColor: neutralVisual.foregroundColor,
        badgeBg: neutralVisual.softBackground,
        badgeBorder: neutralVisual.borderColor,
        badgeIcon: Icons.info_outline_rounded,
        title: 'Belum Dapat Ditentukan Secara Otomatis',
        message: execution.errorMessage ?? 'Kombinasi indikator saat ini belum dapat diklasifikasikan secara otomatis. Disarankan peninjauan langsung oleh Dosen PA.',
      );
    }

    if (execution.isFailed || result == null) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Gagal Diproses',
        badgeColor: theme.colorScheme.onErrorContainer,
        badgeBg: theme.colorScheme.errorContainer,
        badgeBorder: theme.colorScheme.error.withValues(alpha: 0.40),
        badgeIcon: Icons.error_outline_rounded,
        title: 'Analisis Prioritas Gagal Diproses',
        message:
            execution.errorMessage ??
            'Terjadi kendala saat memproses prioritas pendampingan mahasiswa.',
        showRetry: true,
      );
    }

    final score = result.finalScore ?? 0.0;
    final statusVisual = StudentStatusColorMapper.fromPriority(
      category: result.priorityCategory,
      brightness: theme.brightness,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PriorityBadge(
                  category: result.priorityCategory,
                  score: result.finalScore,
                ),
                if (guidance != null)
                  StatusBadge(
                    label: guidance.urgencyFrame,
                    color: colors.brandSecondary,
                    backgroundColor: colors.surfaceSubtle,
                    borderColor: colors.cardBorder,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Skor Prioritas Pendampingan: ${AppFormatters.formatScore(result.finalScore)} / 100',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (guidance != null) ...[
              const SizedBox(height: 4),
              Text(
                guidance.headline,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: statusVisual.foregroundColor,
                ),
              ),
            ],
            const SizedBox(height: 14),
            _PriorityBandGauge(score: score, colors: colors),
            if (guidance != null) ...[
              const SizedBox(height: 14),
              Text(guidance.interpretation, style: theme.textTheme.bodyMedium),
              if (guidance.contributingFactors.isNotEmpty) ...[
                const Divider(height: 24),
                Text(
                  'Faktor Akademik yang Memengaruhi',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final factor in guidance.contributingFactors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(
                          child: Text(factor, style: theme.textTheme.bodySmall),
                        ),
                      ],
                    ),
                  ),
              ],
              if (guidance.followUpSuggestions.isNotEmpty) ...[
                const Divider(height: 24),
                Text(
                  'Panduan Pendampingan untuk Dosen PA',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final step in guidance.followUpSuggestions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(
                          child: Text(step, style: theme.textTheme.bodySmall),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMessageCard(
    ThemeData theme,
    AdvisightColors colors, {
    required String badgeLabel,
    required Color badgeColor,
    required Color badgeBg,
    required Color badgeBorder,
    required IconData badgeIcon,
    required String title,
    required String message,
    List<String> issues = const [],
    bool showRetry = false,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusBadge(
              label: badgeLabel,
              color: badgeColor,
              backgroundColor: badgeBg,
              borderColor: badgeBorder,
              icon: badgeIcon,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (issues.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final issue in issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.circle, size: 6, color: badgeColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(issue, style: theme.textTheme.bodySmall),
                      ),
                    ],
                  ),
                ),
            ],
            if (showRetry && onRetryAnalysis != null) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: onRetryAnalysis,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba Analisis Lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PriorityBandGauge extends StatelessWidget {
  const _PriorityBandGauge({required this.score, required this.colors});

  final double score;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalized = (score.clamp(0.0, 100.0)) / 100.0;
    final lowVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.low,
      brightness: theme.brightness,
    );
    final medVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.medium,
      brightness: theme.brightness,
    );
    final highVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.high,
      brightness: theme.brightness,
    );

    return Semantics(
      label:
          'Posisi skor prioritas ${score.toStringAsFixed(2)} pada rentang 0 sampai 100',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final markerLeft = (constraints.maxWidth * normalized - 6).clamp(
                0.0,
                constraints.maxWidth - 12,
              );
              return SizedBox(
                height: 20,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: SizedBox(
                        height: 10,
                        child: Row(
                          children: [
                            Expanded(
                              flex: 35,
                              child: Container(color: lowVis.accentColor),
                            ),
                            Expanded(
                              flex: 30,
                              child: Container(color: medVis.accentColor),
                            ),
                            Expanded(
                              flex: 35,
                              child: Container(color: highVis.accentColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: markerLeft,
                      child: Container(
                        width: 12,
                        height: 18,
                        decoration: BoxDecoration(
                          color: colors.brandPrimary,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: theme.scaffoldBackgroundColor,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '0 (Aman)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              Expanded(
                child: Text(
                  'Perlu Diperhatikan',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              Expanded(
                child: Text(
                  '100 (Tinggi)',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
