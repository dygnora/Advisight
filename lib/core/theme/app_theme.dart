import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import 'advisight_colors.dart';

/// Material 3 Light and Dark theme system for Advisight.
///
/// Visual identity:
/// - Primary: Deep Academic Indigo/Navy (`#1E3A5F`)
/// - Secondary: Intelligent Teal (`#0D9488`)
/// - Accent: Soft Amber (`#D97706`)
class AppTheme {
  const AppTheme._();

  static const Color primaryColor = Color(0xFF1E3A5F);
  static const Color primaryDarkSurface = Color(0xFF132642);
  static const Color secondaryColor = Color(0xFF0D9488);
  static const Color accentColor = Color(0xFFD97706);

  static const Color lightBackground = Color(0xFFF6F8FB);
  static const Color darkBackground = Color(0xFF0B1220);
  static const Color darkCardColor = Color(0xFF131E33);
  static const Color errorLight = Color(0xFFDC2626);
  static const Color errorDark = Color(0xFFF87171);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      primary: primaryColor,
      secondary: secondaryColor,
      tertiary: accentColor,
      surface: lightBackground,
      error: errorLight,
      brightness: Brightness.light,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      extensions: const [AdvisightColors.light],
      scaffoldBackground: lightBackground,
      cardColor: Colors.white,
      borderColor: AdvisightColors.light.cardBorder,
      appBarBackground: primaryColor,
      appBarForeground: Colors.white,
      navBarBackground: Colors.white,
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      primary: const Color(0xFF5B8DEF),
      secondary: const Color(0xFF2DD4BF),
      tertiary: const Color(0xFFFBBF24),
      surface: darkBackground,
      error: errorDark,
      brightness: Brightness.dark,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      extensions: const [AdvisightColors.dark],
      scaffoldBackground: darkBackground,
      cardColor: darkCardColor,
      borderColor: AdvisightColors.dark.cardBorder,
      appBarBackground: primaryDarkSurface,
      appBarForeground: Colors.white,
      navBarBackground: darkCardColor,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required List<ThemeExtension<dynamic>> extensions,
    required Color scaffoldBackground,
    required Color cardColor,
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
      textTheme: baseTextTheme.apply(
        bodyColor: colorScheme.onSurface,
        displayColor: colorScheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: appBarBackground,
        foregroundColor: appBarForeground,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardColor,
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
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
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
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.inputRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBarBackground,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.14),
        elevation: 0,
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
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
