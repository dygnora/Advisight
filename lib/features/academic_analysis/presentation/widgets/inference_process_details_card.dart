import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../forward_chaining/domain/config/default_knowledge_base.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/academic_analysis_report.dart';
import 'diagnostic_rule_formatters.dart';
import 'fuzzy_membership_curve_chart.dart';

/// Collapsible technical trace panel showing structured 3-stage Fuzzy Tsukamoto
/// calculations (`1. FUZZIFIKASI`, `2. INFERENSI`, `3. DEFUZZIFIKASI`) with
/// colored membership/consequent curves and plain-text `IF ... AND ... THEN ...`
/// Forward Chaining reasoning without raw underscore fact codes.
class InferenceProcessDetailsCard extends StatelessWidget {
  const InferenceProcessDetailsCard({
    super.key,
    required this.report,
    this.knowledgeBase,
    this.initiallyExpanded = false,
  });

  final AcademicAnalysisReport report;
  final KnowledgeBase? knowledgeBase;
  final bool initiallyExpanded;

  ExpertRule? _findRule(KnowledgeBase kb, String ruleCode) {
    for (final rule in kb.rules) {
      if (rule.code == ruleCode) return rule;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final kb = knowledgeBase ?? DefaultKnowledgeBase.simulationDraft;
    final fuzzyResult = report.fuzzyOutcome?.result;
    final fcResult = report.fcOutcome?.result;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        leading: Icon(Icons.account_tree_outlined, color: colors.brandPrimary),
        title: Text(
          'Detail Proses Sistem',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${report.student.fullName} (NIM ${report.student.nim}) • Tahapan Fuzzy Tsukamoto & Penalaran Forward Chaining',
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
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (fuzzyResult != null)
            ..._buildStructuredFuzzyStages(context, theme, colors, fuzzyResult)
          else
            Text(
              report.fuzzyExecution.errorMessage ??
                  'Detail Fuzzy Tsukamoto tidak tersedia pada laporan ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          const Divider(height: 28),
          Text(
            'Jejak Inferensi Forward Chaining',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          if (fcResult != null)
            ..._buildReadableFcTrace(context, theme, colors, kb, fcResult)
          else
            Text(
              report.fcExecution.errorMessage ??
                  'Detail Forward Chaining tidak tersedia pada laporan ini.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildStructuredFuzzyStages(
    BuildContext context,
    ThemeData theme,
    AdvisightColors colors,
    TsukamotoResult fuzzyResult,
  ) {
    final fuzzyConfig = TsukamotoConfig.simulationDraft;
    final activeRules = fuzzyResult.activeRules;
    final inactiveRules = fuzzyResult.ruleEvaluations
        .where((r) => !r.isActive)
        .toList(growable: false);
    final statusVisual = StudentStatusColorMapper.fromPriority(
      category: fuzzyResult.priorityCategory,
      brightness: theme.brightness,
    );

    final numeratorTerms = activeRules
        .map(
          (e) =>
              '(${e.alphaPredicate.toStringAsFixed(4)} × ${e.crispZ.toStringAsFixed(2)})',
        )
        .join(' + ');
    final denominatorTerms = activeRules
        .map((e) => e.alphaPredicate.toStringAsFixed(4))
        .join(' + ');

    return [
      // Tahap 1: Fuzzifikasi
      const DiagnosticStageHeader(
        stepNumber: 1,
        title: 'FUZZIFIKASI',
        subtitle: 'Mengubah nilai input tegas (crisp) menjadi derajat keanggotaan μ(x) pada setiap himpunan fuzzy [0, 1].',
      ),
      const SizedBox(height: 10),
      _FuzzificationVariableBox(
        variableTitle: 'Variabel 1: IPK',
        inputValueText: fuzzyResult.input.gpa.toStringAsFixed(2),
        domainText: 'Domain 0.00 – 4.00',
        membership: fuzzyResult.gpaMembership,
        curveChart: FuzzyVariableCurveChart(
          sets: fuzzyConfig.gpaSets,
          minDomain: 0.0,
          maxDomain: 4.0,
          inputValue: fuzzyResult.input.gpa,
          membership: fuzzyResult.gpaMembership,
        ),
      ),
      const SizedBox(height: 10),
      _FuzzificationVariableBox(
        variableTitle: 'Variabel 2: Rata-rata Kehadiran',
        inputValueText: '${fuzzyResult.input.attendance.toStringAsFixed(1)}%',
        domainText: 'Domain 0 – 100%',
        membership: fuzzyResult.attendanceMembership,
        curveChart: FuzzyVariableCurveChart(
          sets: fuzzyConfig.attendanceSets,
          minDomain: 0.0,
          maxDomain: 100.0,
          inputValue: fuzzyResult.input.attendance,
          membership: fuzzyResult.attendanceMembership,
          valueSuffix: '%',
        ),
      ),
      const SizedBox(height: 10),
      _FuzzificationVariableBox(
        variableTitle: 'Variabel 3: Self-Efficacy Akademik',
        inputValueText: fuzzyResult.input.selfEfficacy.toStringAsFixed(2),
        domainText: 'Domain 1.00 – 4.00',
        membership: fuzzyResult.selfEfficacyMembership,
        curveChart: FuzzyVariableCurveChart(
          sets: fuzzyConfig.selfEfficacySets,
          minDomain: 1.0,
          maxDomain: 4.0,
          inputValue: fuzzyResult.input.selfEfficacy,
          membership: fuzzyResult.selfEfficacyMembership,
        ),
      ),
      const SizedBox(height: 16),

      // Tahap 2: Inferensi
      const DiagnosticStageHeader(
        stepNumber: 2,
        title: 'INFERENSI',
        subtitle: 'Mengevaluasi aturan IF–AND–THEN: menghitung α-predikat = min(μ₁, μ₂, μ₃) dan memetakannya ke nilai z pada kurva konsekuen.',
      ),
      const SizedBox(height: 10),
      FuzzyConsequentCurveChart(
        lowConsequent: fuzzyConfig.lowPriorityConsequent,
        highConsequent: fuzzyConfig.highPriorityConsequent,
        activeRules: activeRules,
        finalScore: fuzzyResult.finalScore,
      ),
      const SizedBox(height: 10),
      Text(
        'Aturan aktif (${activeRules.length} dari ${fuzzyResult.ruleEvaluations.length} kombinasi bernilai α-predikat > 0):',
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      if (activeRules.isEmpty)
        Text(
          'Tidak ada aturan dengan α-predikat > 0.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final eval in activeRules)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ColoredIfThenRuleCard(
              ruleCode: 'R${eval.rule.ruleNumber}',
              isHighlighted: true,
              conditions: [
                DiagnosticRuleClause(
                  label: 'IPK ${eval.rule.gpaLevel.label}',
                  tone: DiagnosticClauseTone.initialFact,
                ),
                DiagnosticRuleClause(
                  label: 'Kehadiran ${eval.rule.attendanceLevel.label}',
                  tone: DiagnosticClauseTone.initialFact,
                ),
                DiagnosticRuleClause(
                  label: 'Self-Efficacy ${eval.rule.selfEfficacyLevel.label}',
                  tone: DiagnosticClauseTone.initialFact,
                ),
              ],
              conclusions: [
                DiagnosticRuleClause(
                  label: eval.rule.consequent.label,
                  tone: eval.rule.consequent == OutputConsequent.highPriority
                      ? DiagnosticClauseTone.fuzzyHigh
                      : DiagnosticClauseTone.fuzzyLow,
                ),
              ],
              footer: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.cardTheme.color,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'α-predikat = min(${eval.gpaDegree.toStringAsFixed(4)}, '
                      '${eval.attendanceDegree.toStringAsFixed(4)}, '
                      '${eval.selfEfficacyDegree.toStringAsFixed(4)}) '
                      '= ${eval.alphaPredicate.toStringAsFixed(4)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Nilai z${eval.rule.ruleNumber} = ${eval.crispZ.toStringAsFixed(2)}  •  '
                      'Kontribusi (α·z) = ${eval.weightedContribution.toStringAsFixed(4)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      if (inactiveRules.isNotEmpty) ...[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.surfaceSubtle,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.cardBorder),
          ),
          child: Text(
            'Aturan tidak aktif (${inactiveRules.length} aturan bernilai α-predikat = 0): '
            '${inactiveRules.map((r) => 'R${r.rule.ruleNumber}').join(', ')}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),

      // Tahap 3: Defuzzifikasi
      const DiagnosticStageHeader(
        stepNumber: 3,
        title: 'DEFUZZIFIKASI',
        subtitle: 'Metode Rata-Rata Terbobot (Weighted Average) untuk menghasilkan skor crisp prioritas Z* pada rentang 0–100.',
      ),
      const SizedBox(height: 10),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rumus: Z* = Σ(α-predikatᵢ × zᵢ) / Σα-predikatᵢ',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (activeRules.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Pembilang Σ(αᵢ × zᵢ) = $numeratorTerms = ${fuzzyResult.sumAlphaZ.toStringAsFixed(4)}',
                style: theme.textTheme.labelSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Penyebut Σαᵢ = $denominatorTerms = ${fuzzyResult.sumAlpha.toStringAsFixed(4)}',
                style: theme.textTheme.labelSmall,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Z* = ${fuzzyResult.sumAlphaZ.toStringAsFixed(4)} / '
              '${fuzzyResult.sumAlpha.toStringAsFixed(4)} = '
              '${AppFormatters.formatScore(fuzzyResult.finalScore)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: statusVisual.softBackground,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: statusVisual.borderColor),
        ),
        child: Row(
          children: [
            Icon(
              statusVisual.icon,
              size: 18,
              color: statusVisual.foregroundColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Kesimpulan: Skor Prioritas Z* = ${AppFormatters.formatScore(fuzzyResult.finalScore)} / 100 '
                '(${statusVisual.label})',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: statusVisual.foregroundColor,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildReadableFcTrace(
    BuildContext context,
    ThemeData theme,
    AdvisightColors colors,
    KnowledgeBase kb,
    ForwardChainingResult fcResult,
  ) {
    return [
      const DiagnosticStageHeader(
        stepNumber: 1,
        title: 'FAKTA AWAL',
        subtitle: 'Kondisi awal mahasiswa yang diekstrak dari nilai IPK, rata-rata kehadiran, dan kuesioner Self-Efficacy.',
      ),
      const SizedBox(height: 8),
      if (fcResult.initialFacts.isEmpty)
        Text(
          'Tidak ada fakta awal yang tercatat.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final code in fcResult.initialFacts)
          DiagnosticBulletItem(
            label: formatFcFactLabel(code, kb),
            tone: toneForFcFact(code, kb),
          ),
      const SizedBox(height: 14),
      const DiagnosticStageHeader(
        stepNumber: 2,
        title: 'ITERASI PENALARAN (IF – AND – THEN)',
        subtitle: 'Aturan yang aktif secara bertahap hingga tidak ada fakta baru lagi yang dapat diturunkan.',
      ),
      const SizedBox(height: 8),
      if (fcResult.iterations.isEmpty)
        Text(
          'Tidak ada aturan yang dieksekusi pada iterasi Forward Chaining.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final iter in fcResult.iterations) ...[
          Builder(
            builder: (context) {
              final ruleDef = _findRule(kb, iter.firedRuleCode);
              final conclusionCodes = iter.producedFacts.isNotEmpty
                  ? iter.producedFacts
                  : (ruleDef?.conclusions ?? const <String>[]);
              final clauses = conclusionCodes.isNotEmpty
                  ? conclusionCodes
                        .map(
                          (c) => DiagnosticRuleClause(
                            label: formatFcFactLabel(c, kb),
                            tone: toneForFcFact(c, kb),
                          ),
                        )
                        .toList(growable: false)
                  : const [
                      DiagnosticRuleClause(
                        label: 'Fakta tujuan sudah ada di Working Memory',
                        tone: DiagnosticClauseTone.neutral,
                      ),
                    ];

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ColoredIfThenRuleCard(
                  ruleCode:
                      'Iterasi ${iter.iterationNumber} • ${iter.firedRuleCode}',
                  ruleTitle: iter.firedRuleName,
                  isHighlighted: iter.producedFacts.isNotEmpty,
                  conditions: iter.matchedConditions
                      .map(
                        (c) => DiagnosticRuleClause(
                          label: formatFcFactLabel(c, kb),
                          tone: toneForFcFact(c, kb),
                        ),
                      )
                      .toList(growable: false),
                  conclusions: clauses,
                  footer: Text(
                    iter.producedFacts.isNotEmpty
                        ? 'Fakta baru ditambahkan ke Working Memory: ${iter.producedFacts.map((c) => formatFcFactLabel(c, kb)).join(', ')}'
                        : 'Aturan aktif (kondisi terpenuhi), namun fakta kesimpulan sudah tersedia di Working Memory sehingga tidak diduplikasi.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontStyle: iter.producedFacts.isEmpty
                          ? FontStyle.italic
                          : FontStyle.normal,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      const SizedBox(height: 14),
      const DiagnosticStageHeader(
        stepNumber: 3,
        title: 'HASIL WORKING MEMORY & REKOMENDASI',
        subtitle: 'Ringkasan fakta turunan, seluruh fakta akhir di memori kerja, dan asal pembentukan rekomendasi PA.',
      ),
      const SizedBox(height: 10),
      Text(
        'Fakta Turunan (${fcResult.derivedFacts.length}):',
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      if (fcResult.derivedFacts.isEmpty)
        Text(
          '-',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        )
      else
        for (final code in fcResult.derivedFacts)
          DiagnosticBulletItem(
            label: formatFcFactLabel(code, kb),
            tone: toneForFcFact(code, kb),
          ),
      const SizedBox(height: 10),
      Text(
        'Working Memory Akhir (${fcResult.finalWorkingMemory.length} fakta):',
        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      for (final code in fcResult.finalWorkingMemory)
        DiagnosticBulletItem(
          label: formatFcFactLabel(code, kb),
          tone: toneForFcFact(code, kb),
        ),
      if (fcResult.recommendations.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          'Provenance Rekomendasi (${fcResult.recommendations.length}):',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        for (final rec in fcResult.recommendations)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rec.recommendation.title,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pendukung: ${rec.supportingFactCodes.map((c) => formatFcFactLabel(c, kb)).join(', ')}  •  '
                    'Aturan: ${rec.triggeredByRuleCodes.join(', ')}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ];
  }
}

class _FuzzificationVariableBox extends StatelessWidget {
  const _FuzzificationVariableBox({
    required this.variableTitle,
    required this.inputValueText,
    required this.domainText,
    required this.membership,
    required this.curveChart,
  });

  final String variableTitle;
  final String inputValueText;
  final String domainText;
  final VariableMembership membership;
  final Widget curveChart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$variableTitle  •  Input x = $inputValueText  ($domainText)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          curveChart,
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _DegreePlainLabel(
                label: 'μ Rendah',
                degree: membership.low,
                tone: DiagnosticClauseTone.fuzzyHigh,
              ),
              _DegreePlainLabel(
                label: 'μ Sedang',
                degree: membership.medium,
                tone: DiagnosticClauseTone.derivedIndication,
              ),
              _DegreePlainLabel(
                label: 'μ Tinggi',
                degree: membership.high,
                tone: DiagnosticClauseTone.fuzzyLow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DegreePlainLabel extends StatelessWidget {
  const _DegreePlainLabel({
    required this.label,
    required this.degree,
    required this.tone,
  });

  final String label;
  final double degree;
  final DiagnosticClauseTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isActive = degree > 0.0;
    final color = isActive
        ? clauseTextColor(context, tone)
        : theme.colorScheme.onSurfaceVariant;

    return Text(
      '$label = ${degree.toStringAsFixed(4)}',
      style: theme.textTheme.bodySmall?.copyWith(
        fontWeight: isActive ? FontWeight.w800 : FontWeight.w400,
        color: color,
      ),
    );
  }
}
