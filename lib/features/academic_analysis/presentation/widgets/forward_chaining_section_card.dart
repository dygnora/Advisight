import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays Forward Chaining outputs as **Indikasi Permasalahan Akademik**
/// (never diagnosis), showing each derived indication, its producing rules,
/// supporting facts, and mapped PA recommendations from the active KB v1.0.
class ForwardChainingSectionCard extends StatelessWidget {
  const ForwardChainingSectionCard({
    super.key,
    required this.execution,
    required this.summaryPerspective,
    required this.knowledgeBase,
    this.onRetryAnalysis,
  });

  final MethodExecutionOverview<FcAnalysisOutcome> execution;
  final ForwardChainingPerspectiveSummary summaryPerspective;
  final KnowledgeBase knowledgeBase;
  final VoidCallback? onRetryAnalysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final outcome = execution.outcome;
    final result = outcome?.result;

    if (execution.isNotReady) {
      return _buildStatusCard(
        theme,
        colors,
        badgeLabel: 'Data Sistem Pakar Belum Siap',
        badgeColor: colors.incompleteWarning,
        badgeIcon: Icons.hourglass_bottom_rounded,
        title: 'Forward Chaining Belum Dapat Dijalankan',
        message: execution.readiness.summaryMessage,
        issues: execution.readiness.issues,
      );
    }

    if (execution.isNoResult) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge(
                label: 'Tidak Ada Rule Terpenuhi (Bukan Kegagalan)',
                color: colors.brandPrimary,
                icon: Icons.rule_outlined,
              ),
              const SizedBox(height: 10),
              Text(
                'Belum Ada Indikasi Permasalahan dari Basis Pengetahuan Saat Ini',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Inferensi Forward Chaining berhasil dijalankan pada basis pengetahuan '
                '${result?.kbVersion ?? knowledgeBase.version}, namun tidak ada aturan '
                'yang terpenuhi berdasarkan fakta awal yang tersedia. Hal tersebut '
                'tidak otomatis berarti mahasiswa tidak memiliki permasalahan akademik; '
                'disarankan konfirmasi langsung oleh Dosen PA.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (summaryPerspective.conditionBullets.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Fakta Kondisi Awal Tercatat:',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final bullet in summaryPerspective.conditionBullets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $bullet', style: theme.textTheme.bodySmall),
                  ),
              ],
            ],
          ),
        ),
      );
    }

    if (execution.isFailed || result == null) {
      return _buildStatusCard(
        theme,
        colors,
        badgeLabel: 'Gagal Diproses',
        badgeColor: colors.priorityHigh,
        badgeIcon: Icons.error_outline_rounded,
        title: 'Evaluasi Forward Chaining Gagal',
        message:
            execution.errorMessage ??
            'Terjadi kesalahan teknis saat menjalankan Forward Chaining.',
        showRetry: true,
      );
    }

    final derivedCards = _buildDerivedIndicationEntries(result);
    final recommendations = summaryPerspective.recommendations;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusBadge(
                      label: 'Basis Pengetahuan ${result.kbVersion} (R01–R16)',
                      color: colors.brandSecondary,
                      icon: Icons.verified_outlined,
                    ),
                    StatusBadge(
                      label: '${result.firedRuleCodes.length} Rule Aktif',
                      color: colors.brandPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Fakta Awal yang Terbentuk',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final code in result.initialFacts)
                      _FactPill(
                        code: code,
                        fact: knowledgeBase.findFact(code),
                        color: colors.brandPrimary,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (derivedCards.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < derivedCards.length; i++) ...[
            _IndicationDetailCard(entry: derivedCards[i], colors: colors),
            if (i < derivedCards.length - 1) const SizedBox(height: 10),
          ],
        ],
        if (recommendations.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Rekomendasi Tindakan Pendampingan PA (${recommendations.length})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < recommendations.length; i++) ...[
            _RecommendationActionCard(
              digest: recommendations[i],
              colors: colors,
            ),
            if (i < recommendations.length - 1) const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  List<_DerivedIndicationEntry> _buildDerivedIndicationEntries(
    ForwardChainingResult result,
  ) {
    final recByCode = {
      for (final rec in summaryPerspective.recommendations) rec.code: rec,
    };

    final derivedCodes = <String>[];
    for (final code in result.derivedFacts) {
      final fact = knowledgeBase.findFact(code);
      if (fact?.type == FactType.derived ||
          (fact == null && !code.startsWith('GOAL_'))) {
        derivedCodes.add(code);
      }
    }

    final list = <_DerivedIndicationEntry>[];
    for (final code in derivedCodes) {
      final fact = knowledgeBase.findFact(code);
      final producerRules = <String>[];
      final supportingFacts = <String>{};
      final stage2Rules = <String>{};

      for (final iter in result.iterations) {
        if (iter.producedFacts.contains(code)) {
          producerRules.add(iter.firedRuleCode);
          supportingFacts.addAll(iter.matchedConditions);
        }
        if (iter.matchedConditions.contains(code)) {
          stage2Rules.add(iter.firedRuleCode);
        }
      }

      final relatedRecs = <FcRecommendationDigest>[];
      for (final rec in recByCode.values) {
        if (rec.triggeredByRuleCodes.any(stage2Rules.contains)) {
          relatedRecs.add(rec);
        }
      }

      list.add(
        _DerivedIndicationEntry(
          factCode: code,
          title: fact?.name ?? code,
          description:
              fact?.description ??
              'Indikasi akademik teridentifikasi dari aturan.',
          producerRules: producerRules,
          supportingFacts: supportingFacts
              .map((fCode) => knowledgeBase.findFact(fCode)?.name ?? fCode)
              .toList(growable: false),
          relatedRecommendations: relatedRecs,
        ),
      );
    }

    return list;
  }

  Widget _buildStatusCard(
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

class _DerivedIndicationEntry {
  const _DerivedIndicationEntry({
    required this.factCode,
    required this.title,
    required this.description,
    required this.producerRules,
    required this.supportingFacts,
    required this.relatedRecommendations,
  });

  final String factCode;
  final String title;
  final String description;
  final List<String> producerRules;
  final List<String> supportingFacts;
  final List<FcRecommendationDigest> relatedRecommendations;
}

class _FactPill extends StatelessWidget {
  const _FactPill({
    required this.code,
    required this.fact,
    required this.color,
  });

  final String code;
  final Fact? fact;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        fact?.name ?? code,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _IndicationDetailCard extends StatelessWidget {
  const _IndicationDetailCard({required this.entry, required this.colors});

  final _DerivedIndicationEntry entry;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPositive =
        entry.factCode == 'INDIKASI_KONDISI_BAIK' ||
        entry.factCode == 'INDIKASI_KONSULTASI_BERKALA';
    final badgeColor = isPositive ? colors.priorityLow : colors.brandSecondary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: entry.producerRules.isNotEmpty
                      ? 'Aturan ${entry.producerRules.join(', ')}'
                      : 'Indikasi Sistem',
                  color: badgeColor,
                  icon: Icons.lightbulb_outline_rounded,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              entry.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(entry.description, style: theme.textTheme.bodyMedium),
            if (entry.supportingFacts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Fakta Pendukung:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              for (final factName in entry.supportingFacts)
                Text('• $factName', style: theme.textTheme.bodySmall),
            ],
            if (entry.relatedRecommendations.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Rekomendasi Terkait:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final rec in entry.relatedRecommendations)
                    StatusBadge(
                      label: rec.title,
                      color: colors.brandPrimary,
                      icon: Icons.task_alt_rounded,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecommendationActionCard extends StatelessWidget {
  const _RecommendationActionCard({required this.digest, required this.colors});

  final FcRecommendationDigest digest;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: digest.category,
                  color: colors.brandPrimary,
                  icon: Icons.recommend_outlined,
                ),
                if (digest.triggeredByRuleCodes.isNotEmpty)
                  StatusBadge(
                    label: 'Rule: ${digest.triggeredByRuleCodes.join(', ')}',
                    color: colors.brandSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              digest.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              digest.whyAppears,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (digest.advisorSteps.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Pertimbangan Langkah Pendampingan:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              for (final step in digest.advisorSteps)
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
}
