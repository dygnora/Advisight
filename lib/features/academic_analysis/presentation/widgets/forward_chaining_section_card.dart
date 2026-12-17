import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Displays PA-centric Academic Issue Indications and Follow-up Recommendations
/// without exposing rule codes, knowledge base jargon, or raw fact codes.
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
    final neutralVisual = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: theme.brightness,
      hasIncompleteData: execution.isNotReady,
      evaluationFailed: execution.isFailed || execution.isNoResult,
    );

    if (execution.isNotReady) {
      return _buildStatusCard(
        theme,
        colors,
        badgeLabel: 'Data Belum Siap',
        badgeColor: neutralVisual.foregroundColor,
        badgeBg: neutralVisual.softBackground,
        badgeBorder: neutralVisual.borderColor,
        badgeIcon: Icons.hourglass_bottom_rounded,
        title: 'Analisis Permasalahan Akademik Belum Dapat Dijalankan',
        message: 'Indikator akademik atau kuesioner yang diperlukan untuk mendeteksi indikasi permasalahan belum lengkap.',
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
                label: 'Tidak Ada Indikasi Terdeteksi',
                color: colors.brandPrimary,
                backgroundColor: colors.surfaceSubtle,
                borderColor: colors.cardBorder,
                icon: Icons.info_outline_rounded,
              ),
              const SizedBox(height: 10),
              Text(
                'Belum Ada Indikasi Permasalahan Spesifik yang Terdeteksi',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Analisis terhadap data saat ini tidak menemukan pola indikasi permasalahan khusus. Kondisi ini tidak otomatis menjamin mahasiswa bebas kendala; konfirmasi langsung oleh Dosen PA tetap disarankan.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (summaryPerspective.conditionBullets.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Kondisi Akademik Tercatat:',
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
        badgeColor: theme.colorScheme.onErrorContainer,
        badgeBg: theme.colorScheme.errorContainer,
        badgeBorder: theme.colorScheme.error.withValues(alpha: 0.40),
        badgeIcon: Icons.error_outline_rounded,
        title: 'Analisis Permasalahan Akademik Gagal',
        message: execution.errorMessage ?? 'Terjadi kendala saat menyusun indikasi permasalahan dan rekomendasi.',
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
                Text(
                  'Kondisi Akademik yang Teramati',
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
                      _ConditionPill(
                        label: knowledgeBase.findFact(code)?.name ?? code,
                        colors: colors,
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
      final supportingFacts = <String>{};
      final stage2Rules = <String>{};

      for (final iter in result.iterations) {
        if (iter.producedFacts.contains(code)) {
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
          description: fact?.description ?? 'Indikasi kondisi akademik yang perlu mendapat perhatian Dosen PA.',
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

class _DerivedIndicationEntry {
  const _DerivedIndicationEntry({
    required this.factCode,
    required this.title,
    required this.description,
    required this.supportingFacts,
    required this.relatedRecommendations,
  });

  final String factCode;
  final String title;
  final String description;
  final List<String> supportingFacts;
  final List<FcRecommendationDigest> relatedRecommendations;
}

class _ConditionPill extends StatelessWidget {
  const _ConditionPill({required this.label, required this.colors});

  final String label;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colors.brandPrimary,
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
    final positiveVisual = isPositive
        ? StudentStatusColorMapper.fromPriority(
            category: PriorityCategory.low,
            brightness: theme.brightness,
          )
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusBadge(
              label: isPositive ? 'Kondisi Positif' : 'Indikasi Perhatian',
              color: positiveVisual?.foregroundColor ?? colors.brandPrimary,
              backgroundColor:
                  positiveVisual?.softBackground ?? colors.surfaceSubtle,
              borderColor: positiveVisual?.borderColor ?? colors.cardBorder,
              icon: isPositive
                  ? Icons.check_circle_outline_rounded
                  : Icons.lightbulb_outline_rounded,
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
                'Kondisi Pendukung:',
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
                'Tindak Lanjut Terkait:',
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
                      backgroundColor: colors.surfaceSubtle,
                      borderColor: colors.cardBorder,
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
            if (digest.category.trim().isNotEmpty) ...[
              StatusBadge(
                label: digest.category,
                color: colors.brandSecondary,
                backgroundColor: colors.surfaceSubtle,
                borderColor: colors.cardBorder,
                icon: Icons.recommend_outlined,
              ),
              const SizedBox(height: 8),
            ],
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
                'Langkah Tindak Lanjut PA:',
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
