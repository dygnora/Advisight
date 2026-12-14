import 'package:flutter/material.dart';

/// Semantic and brand color tokens for Advisight exposed via [ThemeExtension].
@immutable
class AdvisightColors extends ThemeExtension<AdvisightColors> {
  const AdvisightColors({
    required this.brandPrimary,
    required this.brandSecondary,
    required this.brandAccent,
    required this.priorityHigh,
    required this.priorityMedium,
    required this.priorityLow,
    required this.incompleteWarning,
    required this.surfaceSubtle,
    required this.cardBorder,
  });

  final Color brandPrimary;
  final Color brandSecondary;
  final Color brandAccent;
  final Color priorityHigh;
  final Color priorityMedium;
  final Color priorityLow;
  final Color incompleteWarning;
  final Color surfaceSubtle;
  final Color cardBorder;

  static const light = AdvisightColors(
    brandPrimary: Color(0xFF1E3A5F),
    brandSecondary: Color(0xFF0D9488),
    brandAccent: Color(0xFFD97706),
    priorityHigh: Color(0xFFDC2626),
    priorityMedium: Color(0xFFD97706),
    priorityLow: Color(0xFF15803D),
    incompleteWarning: Color(0xFFB45309),
    surfaceSubtle: Color(0xFFEEF3F9),
    cardBorder: Color(0xFFE2E8F0),
  );

  static const dark = AdvisightColors(
    brandPrimary: Color(0xFF5B8DEF),
    brandSecondary: Color(0xFF2DD4BF),
    brandAccent: Color(0xFFFBBF24),
    priorityHigh: Color(0xFFF87171),
    priorityMedium: Color(0xFFFBBF24),
    priorityLow: Color(0xFF4ADE80),
    incompleteWarning: Color(0xFFF59E0B),
    surfaceSubtle: Color(0xFF1A2842),
    cardBorder: Color(0xFF24334F),
  );

  @override
  AdvisightColors copyWith({
    Color? brandPrimary,
    Color? brandSecondary,
    Color? brandAccent,
    Color? priorityHigh,
    Color? priorityMedium,
    Color? priorityLow,
    Color? incompleteWarning,
    Color? surfaceSubtle,
    Color? cardBorder,
  }) {
    return AdvisightColors(
      brandPrimary: brandPrimary ?? this.brandPrimary,
      brandSecondary: brandSecondary ?? this.brandSecondary,
      brandAccent: brandAccent ?? this.brandAccent,
      priorityHigh: priorityHigh ?? this.priorityHigh,
      priorityMedium: priorityMedium ?? this.priorityMedium,
      priorityLow: priorityLow ?? this.priorityLow,
      incompleteWarning: incompleteWarning ?? this.incompleteWarning,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      cardBorder: cardBorder ?? this.cardBorder,
    );
  }

  @override
  AdvisightColors lerp(ThemeExtension<AdvisightColors>? other, double t) {
    if (other is! AdvisightColors) return this;
    return AdvisightColors(
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      brandSecondary: Color.lerp(brandSecondary, other.brandSecondary, t)!,
      brandAccent: Color.lerp(brandAccent, other.brandAccent, t)!,
      priorityHigh: Color.lerp(priorityHigh, other.priorityHigh, t)!,
      priorityMedium: Color.lerp(priorityMedium, other.priorityMedium, t)!,
      priorityLow: Color.lerp(priorityLow, other.priorityLow, t)!,
      incompleteWarning: Color.lerp(
        incompleteWarning,
        other.incompleteWarning,
        t,
      )!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
    );
  }
}

extension AdvisightColorsContext on BuildContext {
  AdvisightColors get advisightColors =>
      Theme.of(this).extension<AdvisightColors>() ?? AdvisightColors.light;
}
