import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Collapsible technical trace panel showing exact Fuzzy Tsukamoto rule
/// evaluations (alpha, z_i, weighted sum) and Forward Chaining inference
/// iterations (preserving provenance and empty `producedFacts` explanations
/// such as R11/R14 firing after R10).
class InferenceProcessDetailsCard extends StatelessWidget {
  const InferenceProcessDetailsCard({super.key, required this.report});

  final AcademicAnalysisReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final fuzzyResult = report.fuzzyOutcome?.result;
    final fcResult = report.fcOutcome?.result;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Icon(Icons.account_tree_outlined, color: colors.brandPrimary),
        title: Text(
          'Detail Proses Sistem',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Buka untuk meninjau jejak rule Fuzzy Tsukamoto & iterasi Forward Chaining',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          const Divider(),
          const SizedBox(height: 8),
          Text(
            'Jejak Inferensi Fuzzy Tsukamoto',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (fuzzyResult != null) ...[
            Text(
              'Aturan aktif (${fuzzyResult.activeRules.length} dari ${fuzzyResult.ruleEvaluations.length} kombinasi):',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (fuzzyResult.activeRules.isEmpty)
              Text(
                'Tidak ada aturan dengan alpha-predikat > 0.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final eval in fuzzyResult.activeRules)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rule #${eval.rule.ruleNumber}: ${eval.rule.expression}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'α = ${eval.alphaPredicate.toStringAsFixed(4)} • '
                          'z = ${eval.crispZ.toStringAsFixed(2)} • '
                          'α·z = ${eval.weightedContribution.toStringAsFixed(4)}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 4),
            Text(
              'Defuzzifikasi Z* = ∑(αᵢ·zᵢ) / ∑αᵢ = '
              '${fuzzyResult.sumAlphaZ.toStringAsFixed(4)} / '
              '${fuzzyResult.sumAlpha.toStringAsFixed(4)} = '
              '${AppFormatters.formatScore(fuzzyResult.finalScore)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ] else ...[
            Text(
              report.fuzzyExecution.errorMessage ??
                  'Detail Fuzzy Tsukamoto tidak tersedia pada laporan ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const Divider(height: 24),
          Text(
            'Jejak Inferensi Forward Chaining',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (fcResult != null) ...[
            Text(
              'Fakta Awal (${fcResult.initialFacts.length}): ${fcResult.initialFacts.join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Fakta Turunan (${fcResult.derivedFacts.length}): '
              '${fcResult.derivedFacts.isEmpty ? '-' : fcResult.derivedFacts.join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Iterasi Eksekusi Aturan (${fcResult.iterations.length}):',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            if (fcResult.iterations.isEmpty)
              Text(
                'Tidak ada aturan yang dieksekusi pada iterasi Forward Chaining.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (final iter in fcResult.iterations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusBadge(
                              label:
                                  'Iterasi ${iter.iterationNumber} • ${iter.firedRuleCode}',
                              color: colors.brandPrimary,
                            ),
                            Text(
                              iter.firedRuleName,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kondisi cocok: ${iter.matchedConditions.join(' ∧ ')}',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 2),
                        if (iter.producedFacts.isNotEmpty)
                          Text(
                            'Fakta baru: ${iter.producedFacts.join(', ')}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.brandSecondary,
                            ),
                          )
                        else
                          Text(
                            'Fakta baru: [] — Rule aktif (kondisi terpenuhi), '
                            'tetapi tidak menghasilkan fakta baru karena fakta '
                            'tujuan sudah ada di Working Memory.',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontStyle: FontStyle.italic,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 4),
            Text(
              'Working Memory Akhir (${fcResult.finalWorkingMemory.length}): '
              '${fcResult.finalWorkingMemory.join(', ')}',
              style: theme.textTheme.labelSmall,
            ),
            if (fcResult.recommendations.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Provenance Rekomendasi:',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              for (final rec in fcResult.recommendations)
                Text(
                  '• ${rec.recommendation.code} ← Fakta: ${rec.supportingFactCodes.join(', ')} | Rule: ${rec.triggeredByRuleCodes.join(', ')}',
                  style: theme.textTheme.labelSmall,
                ),
            ],
          ] else ...[
            Text(
              report.fcExecution.errorMessage ??
                  'Detail Forward Chaining tidak tersedia pada laporan ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
