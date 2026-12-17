import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';

/// Visual classification for a single condition or conclusion token inside
/// an `IF ... AND ... THEN ...` rule card.
enum DiagnosticClauseTone {
  neutral,
  initialFact,
  derivedIndication,
  goalAction,
  fuzzyLow,
  fuzzyHigh,
}

/// Structured representation of one condition/conclusion token without raw `_`.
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

/// Renders a rule as a color-coded `IF [c1] AND [c2] ... THEN [out]` block
/// with clean contrast in both Light and Dark Mode.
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

    final ifBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFE8F0FE);
    final ifFg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
    final andBg = isDark ? const Color(0xFF2B2418) : const Color(0xFFFEF3C7);
    final andFg = isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
    final thenBg = isDark ? const Color(0xFF1A2B21) : const Color(0xFFEAF4EC);
    final thenFg = isDark ? const Color(0xFFBBE2C8) : const Color(0xFF28563A);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted ? colors.surfaceSubtle : theme.cardTheme.color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.35)
              : colors.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ruleCode != null || ruleTitle != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (ruleCode != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ruleCode!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                if (ruleTitle != null)
                  Text(
                    ruleTitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _KeywordChip(label: 'IF', bg: ifBg, fg: ifFg),
              for (var i = 0; i < conditions.length; i++) ...[
                _ClausePill(clause: conditions[i]),
                if (i < conditions.length - 1)
                  _KeywordChip(label: 'AND', bg: andBg, fg: andFg),
              ],
              _KeywordChip(label: 'THEN', bg: thenBg, fg: thenFg),
              for (final conclusion in conclusions)
                _ClausePill(clause: conclusion),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: fg,
        ),
      ),
    );
  }
}

class _ClausePill extends StatelessWidget {
  const _ClausePill({required this.clause});

  final DiagnosticRuleClause clause;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;

    final (Color bg, Color fg, Color border) = switch (clause.tone) {
      DiagnosticClauseTone.initialFact => (
        isDark ? const Color(0xFF232933) : const Color(0xFFF1F5F9),
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
        isDark ? const Color(0xFF3B4554) : const Color(0xFFCBD5E1),
      ),
      DiagnosticClauseTone.derivedIndication => () {
        final v = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.medium,
          brightness: brightness,
        );
        return (v.softBackground, v.foregroundColor, v.borderColor);
      }(),
      DiagnosticClauseTone.goalAction || DiagnosticClauseTone.fuzzyLow => () {
        final v = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.low,
          brightness: brightness,
        );
        return (v.softBackground, v.foregroundColor, v.borderColor);
      }(),
      DiagnosticClauseTone.fuzzyHigh => () {
        final v = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.high,
          brightness: brightness,
        );
        return (v.softBackground, v.foregroundColor, v.borderColor);
      }(),
      DiagnosticClauseTone.neutral => (
        colors.surfaceSubtle,
        theme.colorScheme.onSurface,
        colors.cardBorder,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        clause.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Compact pill for displaying a single humanized fact outside a rule expression.
class DiagnosticFactPill extends StatelessWidget {
  const DiagnosticFactPill({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final DiagnosticClauseTone tone;

  @override
  Widget build(BuildContext context) {
    return _ClausePill(
      clause: DiagnosticRuleClause(label: label, tone: tone),
    );
  }
}
