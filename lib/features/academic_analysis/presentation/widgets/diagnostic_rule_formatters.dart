import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';

/// Semantic classification for a condition/conclusion phrase inside plain-text rules.
enum DiagnosticClauseTone {
  neutral,
  initialFact,
  derivedIndication,
  goalAction,
  fuzzyLow,
  fuzzyHigh,
}

/// Structured representation of one condition/conclusion phrase without raw `_`.
@immutable
class DiagnosticRuleClause {
  const DiagnosticRuleClause({
    required this.label,
    this.tone = DiagnosticClauseTone.neutral,
  });

  final String label;
  final DiagnosticClauseTone tone;
}

/// Resolves a Forward Chaining fact or recommendation code to a readable label
/// free of raw `_` underscores.
String formatFcFactLabel(
  String code,
  KnowledgeBase kb, {
  bool stripGoalPrefix = true,
}) {
  final fact = kb.findFact(code);
  if (fact != null) {
    var name = fact.name.trim();
    if (stripGoalPrefix && name.startsWith('Goal:')) {
      name = name.substring(5).trim();
    }
    return name.replaceAll('_', ' ');
  }

  for (final rec in kb.recommendations) {
    if (rec.code == code) {
      return rec.title.replaceAll('_', ' ');
    }
  }

  final words = code
      .replaceAll('_', ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((word) {
        final upper = word.toUpperCase();
        if (upper == 'IPK' || upper == 'PA' || upper == 'SE') return upper;
        return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
      })
      .join(' ');
  return words.isEmpty ? code : words;
}

/// Maps a Forward Chaining fact code to its semantic color tone.
DiagnosticClauseTone toneForFcFact(String code, KnowledgeBase kb) {
  final fact = kb.findFact(code);
  if (fact == null) {
    if (code.startsWith('GOAL_') || code.startsWith('REC_')) {
      return DiagnosticClauseTone.goalAction;
    }
    if (code.startsWith('INDIKASI_')) {
      return DiagnosticClauseTone.derivedIndication;
    }
    return DiagnosticClauseTone.initialFact;
  }

  return switch (fact.type) {
    FactType.initial => DiagnosticClauseTone.initialFact,
    FactType.derived => DiagnosticClauseTone.derivedIndication,
    FactType.goal => DiagnosticClauseTone.goalAction,
  };
}

/// Resolves readable foreground color for a [DiagnosticClauseTone] on neutral surfaces.
Color clauseTextColor(BuildContext context, DiagnosticClauseTone tone) {
  final theme = Theme.of(context);
  final brightness = theme.brightness;
  final isDark = brightness == Brightness.dark;

  return switch (tone) {
    DiagnosticClauseTone.initialFact =>
      isDark ? const Color(0xFFD6DEE8) : const Color(0xFF334155),
    DiagnosticClauseTone.derivedIndication =>
      StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.medium,
        brightness: brightness,
      ).foregroundColor,
    DiagnosticClauseTone.goalAction ||
    DiagnosticClauseTone.fuzzyLow => StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.low,
      brightness: brightness,
    ).foregroundColor,
    DiagnosticClauseTone.fuzzyHigh => StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.high,
      brightness: brightness,
    ).foregroundColor,
    DiagnosticClauseTone.neutral => theme.colorScheme.onSurface,
  };
}

/// Numbered stage header mirroring the Fuzzy Tsukamoto calculation pipeline
/// (`1. FUZZIFIKASI`, `2. INFERENSI`, `3. DEFUZZIFIKASI`).
class DiagnosticStageHeader extends StatelessWidget {
  const DiagnosticStageHeader({
    super.key,
    required this.stepNumber,
    required this.title,
    required this.subtitle,
  });

  final int stepNumber;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: scheme.primary, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '$stepNumber',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$stepNumber. $title',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders an `IF ... AND ... THEN ...` rule as clean, colored plain text
/// without pill-button boxes so long rule statements remain easy to read.
class ColoredIfThenRuleCard extends StatelessWidget {
  const ColoredIfThenRuleCard({
    super.key,
    this.ruleCode,
    this.ruleTitle,
    required this.conditions,
    required this.conclusions,
    this.footer,
    this.isHighlighted = false,
  });

  final String? ruleCode;
  final String? ruleTitle;
  final List<DiagnosticRuleClause> conditions;
  final List<DiagnosticRuleClause> conclusions;
  final Widget? footer;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final isDark = theme.brightness == Brightness.dark;

    final ifColor = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
    final andColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
    final thenColor = isDark
        ? const Color(0xFF6DB888)
        : const Color(0xFF28563A);

    final baseStyle = theme.textTheme.bodySmall?.copyWith(height: 1.45);
    final headerParts = <String>[
      if (ruleCode != null && ruleCode!.isNotEmpty) ruleCode!,
      if (ruleTitle != null && ruleTitle!.isNotEmpty) ruleTitle!,
    ];

    final spans = <InlineSpan>[
      TextSpan(
        text: 'IF ',
        style: baseStyle?.copyWith(fontWeight: FontWeight.w800, color: ifColor),
      ),
      for (var i = 0; i < conditions.length; i++) ...[
        TextSpan(
          text: conditions[i].label,
          style: baseStyle?.copyWith(
            fontWeight: FontWeight.w500,
            color: clauseTextColor(context, conditions[i].tone),
          ),
        ),
        if (i < conditions.length - 1)
          TextSpan(
            text: ' AND ',
            style: baseStyle?.copyWith(
              fontWeight: FontWeight.w800,
              color: andColor,
            ),
          ),
      ],
      TextSpan(
        text: ' THEN ',
        style: baseStyle?.copyWith(
          fontWeight: FontWeight.w800,
          color: thenColor,
        ),
      ),
      for (var i = 0; i < conclusions.length; i++) ...[
        TextSpan(
          text: conclusions[i].label,
          style: baseStyle?.copyWith(
            fontWeight: FontWeight.w700,
            color: clauseTextColor(context, conclusions[i].tone),
          ),
        ),
        if (i < conclusions.length - 1) TextSpan(text: ', ', style: baseStyle),
      ],
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted ? colors.surfaceSubtle : theme.cardTheme.color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.30)
              : colors.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (headerParts.isNotEmpty) ...[
            Text(
              headerParts.join(' — '),
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text.rich(TextSpan(children: spans)),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

/// Clean bulleted plain-text item with a semantic color indicator (no pill box).
class DiagnosticBulletItem extends StatelessWidget {
  const DiagnosticBulletItem({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final DiagnosticClauseTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = clauseTextColor(context, tone);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
