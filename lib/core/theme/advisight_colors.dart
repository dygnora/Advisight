import 'package:flutter/material.dart';

/// Monochrome design tokens + contextual muted student status tokens for Advisight.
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
    required this.mutedIcon,
    required this.statusLowBg,
    required this.statusMediumBg,
    required this.statusActionOrange,
    required this.statusActionOrangeBg,
    required this.statusHighBg,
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
  final Color mutedIcon;
  final Color statusLowBg;
  final Color statusMediumBg;
  final Color statusActionOrange;
  final Color statusActionOrangeBg;
  final Color statusHighBg;

  static const light = AdvisightColors(
    brandPrimary: Color(0xFF252525),
    brandSecondary: Color(0xFF555555),
    brandAccent: Color(0xFF3A3A38),
    priorityHigh: Color(0xFFA96F70),
    priorityMedium: Color(0xFFB39A60),
    priorityLow: Color(0xFF718B78),
    incompleteWarning: Color(0xFF6E6E6A),
    surfaceSubtle: Color(0xFFEEEEEC),
    cardBorder: Color(0xFFE2E2DF),
    mutedIcon: Color(0xFFA1A19D),
    statusLowBg: Color(0xFFEDF2ED),
    statusMediumBg: Color(0xFFF5F1E7),
    statusActionOrange: Color(0xFFB98263),
    statusActionOrangeBg: Color(0xFFF5EDE7),
    statusHighBg: Color(0xFFF4EAEA),
  );

  static const dark = AdvisightColors(
    brandPrimary: Color(0xFFF0F0ED),
    brandSecondary: Color(0xFFB8B8B3),
    brandAccent: Color(0xFFD6D6D1),
    priorityHigh: Color(0xFFC48A8B),
    priorityMedium: Color(0xFFC7AF76),
    priorityLow: Color(0xFF8AA490),
    incompleteWarning: Color(0xFFA1A19D),
    surfaceSubtle: Color(0xFF1F1F1D),
    cardBorder: Color(0xFF333330),
    mutedIcon: Color(0xFF8E8E89),
    statusLowBg: Color(0xFF1D2720),
    statusMediumBg: Color(0xFF272217),
    statusActionOrange: Color(0xFFC9977A),
    statusActionOrangeBg: Color(0xFF29201B),
    statusHighBg: Color(0xFF2B1E1F),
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
    Color? mutedIcon,
    Color? statusLowBg,
    Color? statusMediumBg,
    Color? statusActionOrange,
    Color? statusActionOrangeBg,
    Color? statusHighBg,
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
      mutedIcon: mutedIcon ?? this.mutedIcon,
      statusLowBg: statusLowBg ?? this.statusLowBg,
      statusMediumBg: statusMediumBg ?? this.statusMediumBg,
      statusActionOrange: statusActionOrange ?? this.statusActionOrange,
      statusActionOrangeBg: statusActionOrangeBg ?? this.statusActionOrangeBg,
      statusHighBg: statusHighBg ?? this.statusHighBg,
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
      mutedIcon: Color.lerp(mutedIcon, other.mutedIcon, t)!,
      statusLowBg: Color.lerp(statusLowBg, other.statusLowBg, t)!,
      statusMediumBg: Color.lerp(statusMediumBg, other.statusMediumBg, t)!,
      statusActionOrange: Color.lerp(
        statusActionOrange,
        other.statusActionOrange,
        t,
      )!,
      statusActionOrangeBg: Color.lerp(
        statusActionOrangeBg,
        other.statusActionOrangeBg,
        t,
      )!,
      statusHighBg: Color.lerp(statusHighBg, other.statusHighBg, t)!,
    );
  }
}

extension AdvisightColorsContext on BuildContext {
  AdvisightColors get advisightColors =>
      Theme.of(this).extension<AdvisightColors>() ?? AdvisightColors.light;
}
