import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import 'advisight_colors.dart';

/// Monochrome Material 3 Light and Dark theme system for Advisight.
///
/// Visual identity:
/// - Light: Warm Off-White (`#F7F7F5`), Crisp White (`#FFFFFF`), Charcoal (`#252525`),
///   Graphite (`#555555`), Border (`#E2E2DF`)
/// - Dark: Near-Black (`#171717`), Elevated Charcoal (`#242424`), Off-White Ink (`#F0F0ED`)
/// - Color appears only via contextual student status palettes.
class AppTheme {
  const AppTheme._();

  static const Color primaryColor = Color(0xFF252525);
  static const Color secondaryColor = Color(0xFF555555);
  static const Color lightBackground = Color(0xFFF7F7F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSecondary = Color(0xFFEEEEEC);
  static const Color lightBorder = Color(0xFFE2E2DF);
  static const Color lightMuted = Color(0xFFA1A19D);

  static const Color darkBackground = Color(0xFF171717);
  static const Color darkCardColor = Color(0xFF242424);
  static const Color darkSurfaceSecondary = Color(0xFF1F1F1D);
  static const Color darkBorder = Color(0xFF333330);
  static const Color darkInk = Color(0xFFF0F0ED);
  static const Color darkSecondaryInk = Color(0xFFB8B8B3);

  static const Color errorLight = Color(0xFFB3261E);
  static const Color errorDark = Color(0xFFF2B8B5);

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: primaryColor,
      onPrimary: Colors.white,
      primaryContainer: lightSurfaceSecondary,
      onPrimaryContainer: primaryColor,
      secondary: secondaryColor,
      onSecondary: Colors.white,
      secondaryContainer: lightSurfaceSecondary,
      onSecondaryContainer: primaryColor,
      tertiary: Color(0xFF3A3A38),
      onTertiary: Colors.white,
      error: errorLight,
      onError: Colors.white,
      errorContainer: Color(0xFFF9DEDC),
      onErrorContainer: Color(0xFF410E0B),
      surface: lightSurface,
      onSurface: primaryColor,
      surfaceContainerHighest: lightSurfaceSecondary,
      onSurfaceVariant: secondaryColor,
      outline: lightBorder,
      outlineVariant: lightBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      extensions: const [AdvisightColors.light],
      scaffoldBackground: lightBackground,
      cardColor: lightSurface,
      surfaceSecondary: lightSurfaceSecondary,
      borderColor: lightBorder,
      appBarBackground: lightSurface,
      appBarForeground: primaryColor,
      navBarBackground: lightSurface,
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: darkInk,
      onPrimary: darkBackground,
      primaryContainer: darkSurfaceSecondary,
      onPrimaryContainer: darkInk,
      secondary: darkSecondaryInk,
      onSecondary: darkBackground,
      secondaryContainer: darkSurfaceSecondary,
      onSecondaryContainer: darkInk,
      tertiary: Color(0xFFD6D6D1),
      onTertiary: darkBackground,
      error: errorDark,
      onError: Color(0xFF601410),
      errorContainer: Color(0xFF5C1D1A),
      onErrorContainer: Color(0xFFF9DEDC),
      surface: darkCardColor,
      onSurface: darkInk,
      surfaceContainerHighest: darkSurfaceSecondary,
      onSurfaceVariant: darkSecondaryInk,
      outline: darkBorder,
      outlineVariant: darkBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      extensions: const [AdvisightColors.dark],
      scaffoldBackground: darkBackground,
      cardColor: darkCardColor,
      surfaceSecondary: darkSurfaceSecondary,
      borderColor: darkBorder,
      appBarBackground: darkCardColor,
      appBarForeground: darkInk,
      navBarBackground: darkCardColor,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required List<ThemeExtension<dynamic>> extensions,
    required Color scaffoldBackground,
    required Color cardColor,
    required Color surfaceSecondary,
    required Color borderColor,
    required Color appBarBackground,
    required Color appBarForeground,
    required Color navBarBackground,
  }) {
    final baseTextTheme = ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
    ).textTheme;

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: extensions,
      scaffoldBackgroundColor: scaffoldBackground,
      dividerTheme: DividerThemeData(color: borderColor, thickness: 1),
      textTheme: baseTextTheme.apply(
        bodyColor: colorScheme.onSurface,
        displayColor: colorScheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBackground,
        foregroundColor: appBarForeground,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: borderColor)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          borderSide: BorderSide(color: colorScheme.error, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return selected ? colorScheme.primary : cardColor;
        }),
        backgroundColor: cardColor,
        selectedColor: colorScheme.primary,
        secondarySelectedColor: colorScheme.primary,
        surfaceTintColor: Colors.transparent,
        side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected ? colorScheme.primary : borderColor,
          );
        }),
        checkmarkColor: colorScheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: WidgetStateTextStyle.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? colorScheme.onPrimary : colorScheme.onSurface,
          );
        }),
        secondaryLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onPrimary,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 48),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBarBackground,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.10),
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: navBarBackground,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.10),
        selectedIconTheme: IconThemeData(color: colorScheme.primary),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: colorScheme.primary,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
      ),
    );
  }
}
