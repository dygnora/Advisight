import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays Fuzzy Tsukamoto evaluation outputs (score, priority category,
/// meaningful 0–100 priority band gauge, evaluated inputs, fuzzification summary,
/// and PA guidance) strictly from engine results without recomputing in UI.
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

    if (execution.isNotReady) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Data Fuzzy Belum Siap',
        badgeColor: colors.incompleteWarning,
        badgeIcon: Icons.hourglass_bottom_rounded,
        title: 'Evaluasi Fuzzy Tsukamoto Belum Dapat Dijalankan',
        message: execution.readiness.summaryMessage,
        issues: execution.readiness.issues,
      );
    }

    if (execution.isNoResult) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Tidak Ada Aturan Aktif',
        badgeColor: colors.brandPrimary,
        badgeIcon: Icons.rule_outlined,
        title: 'Tidak Ada Aturan Fuzzy yang Aktif (∑αᵢ = 0)',
        message: execution.errorMessage ?? 'Data input lengkap, namun tidak ada aturan pada konfigurasi Fuzzy Tsukamoto yang memiliki alpha-predikat > 0.',
      );
    }

    if (execution.isFailed || result == null) {
      return _buildMessageCard(
        theme,
        colors,
        badgeLabel: 'Gagal Diproses',
        badgeColor: colors.priorityHigh,
        badgeIcon: Icons.error_outline_rounded,
        title: 'Evaluasi Fuzzy Tsukamoto Gagal',
        message:
            execution.errorMessage ??
            'Terjadi kesalahan teknis saat menjalankan Fuzzy Tsukamoto.',
        showRetry: true,
      );
    }

    final score = result.finalScore ?? 0.0;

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
                StatusBadge(
                  label:
                      'Konfigurasi ${result.configVersion} • ${result.activeRules.length}/27 Rule Aktif',
                  color: colors.brandPrimary,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Skor Prioritas Akhir: ${AppFormatters.formatScore(result.finalScore)}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (guidance != null) ...[
              const SizedBox(height: 4),
              Text(
                '${guidance.subBandLabel} • ${guidance.urgencyFrame}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.brandPrimary,
                ),
              ),
            ],
            const SizedBox(height: 14),
            _PriorityBandGauge(score: score, colors: colors),
            if (guidance != null) ...[
              const SizedBox(height: 14),
              Text(guidance.interpretation, style: theme.textTheme.bodyMedium),
            ],
            const Divider(height: 24),
            Text(
              'Nilai Input & Derajat Keanggotaan (Fuzzifikasi)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            _VariableMembershipTile(
              label: 'IPK',
              inputDisplay: AppFormatters.formatGpa(result.input.gpa),
              membership: result.gpaMembership,
            ),
            const SizedBox(height: 8),
            _VariableMembershipTile(
              label: 'Rata-rata Kehadiran',
              inputDisplay: AppFormatters.formatAttendance(
                result.input.attendance,
              ),
              membership: result.attendanceMembership,
            ),
            const SizedBox(height: 8),
            _VariableMembershipTile(
              label: 'Academic Self-Efficacy (Skala 1–4)',
              inputDisplay: AppFormatters.formatSelfEfficacy(
                result.input.selfEfficacy,
              ),
              membership: result.selfEfficacyMembership,
            ),
            const Divider(height: 24),
            Text(
              'Ringkasan Defuzzifikasi Tsukamoto',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Text(
                  '∑αᵢ: ${result.sumAlpha.toStringAsFixed(4)}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  '∑(αᵢ·zᵢ): ${result.sumAlphaZ.toStringAsFixed(4)}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  'Z*: ${AppFormatters.formatScore(result.finalScore)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (guidance != null &&
                guidance.followUpSuggestions.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Panduan Pendampingan (Berdasarkan Skor Fuzzy)',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final step in guidance.followUpSuggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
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
        ),
      ),
    );
  }

  Widget _buildMessageCard(
    ThemeData theme,
    AdvisightColors colors, {
    required String badgeLabel,
    required Color badgeColor,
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
            StatusBadge(label: badgeLabel, color: badgeColor, icon: badgeIcon),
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

    return Semantics(
      label:
          'Posisi skor Fuzzy ${score.toStringAsFixed(2)} pada rentang 0 sampai 100',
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
                              child: Container(
                                color: colors.priorityLow.withValues(
                                  alpha: 0.75,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 30,
                              child: Container(
                                color: colors.priorityMedium.withValues(
                                  alpha: 0.75,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 35,
                              child: Container(
                                color: colors.priorityHigh.withValues(
                                  alpha: 0.75,
                                ),
                              ),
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
                          color: theme.colorScheme.onSurface,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: theme.colorScheme.surface,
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '0 Rendah (≤35)',
                  style: theme.textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Flexible(
                child: Text(
                  'Sedang (35–65)',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Flexible(
                child: Text(
                  'Tinggi (>65) 100',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VariableMembershipTile extends StatelessWidget {
  const _VariableMembershipTile({
    required this.label,
    required this.inputDisplay,
    required this.membership,
  });

  final String label;
  final String inputDisplay;
  final VariableMembership membership;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.advisightColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                inputDisplay,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'μ(Rendah): ${AppFormatters.formatMembership(membership.low)}',
                style: theme.textTheme.labelSmall,
              ),
              Text(
                'μ(Sedang): ${AppFormatters.formatMembership(membership.medium)}',
                style: theme.textTheme.labelSmall,
              ),
              Text(
                'μ(Tinggi): ${AppFormatters.formatMembership(membership.high)}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
