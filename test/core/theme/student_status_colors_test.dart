import 'package:advisight/core/theme/advisight_colors.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/core/theme/student_status_colors.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme Monochrome Palette & StudentStatusColorMapper', () {
    test('configures monochrome Light and Dark scaffolds and surfaces', () {
      expect(AppTheme.lightTheme.brightness, Brightness.light);
      expect(
        AppTheme.lightTheme.scaffoldBackgroundColor,
        const Color(0xFFF7F7F5),
      );
      expect(AppTheme.lightTheme.colorScheme.primary, const Color(0xFF252525));
      expect(
        AppTheme.lightTheme.extension<AdvisightColors>()?.surfaceSubtle,
        const Color(0xFFEEEEEC),
      );

      expect(AppTheme.darkTheme.brightness, Brightness.dark);
      expect(
        AppTheme.darkTheme.scaffoldBackgroundColor,
        const Color(0xFF171717),
      );
      expect(AppTheme.darkTheme.colorScheme.primary, const Color(0xFFF0F0ED));
      expect(
        AppTheme.darkTheme.extension<AdvisightColors>()?.cardBorder,
        const Color(0xFF333330),
      );
    });

    test('configures semantic error tokens distinct from Prioritas Tinggi', () {
      final lightError = AppTheme.lightTheme.colorScheme.error;
      final lightErrorBg = AppTheme.lightTheme.colorScheme.errorContainer;
      final darkError = AppTheme.darkTheme.colorScheme.error;
      final darkErrorBg = AppTheme.darkTheme.colorScheme.errorContainer;

      final highLight = StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.high,
        brightness: Brightness.light,
      );
      final highDark = StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.high,
        brightness: Brightness.dark,
      );

      expect(lightError, const Color(0xFFB3261E));
      expect(lightErrorBg, const Color(0xFFF9DEDC));
      expect(lightError, isNot(highLight.accentColor));
      expect(lightErrorBg, isNot(highLight.softBackground));

      expect(darkError, const Color(0xFFF2B8B5));
      expect(darkErrorBg, const Color(0xFF5C1D1A));
      expect(darkError, isNot(highDark.accentColor));
      expect(darkErrorBg, isNot(highDark.softBackground));
    });

    test('maps PriorityCategory.low to Fresh Sage Green Aman tokens', () {
      final light = StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.low,
        brightness: Brightness.light,
      );
      final dark = StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.low,
        brightness: Brightness.dark,
      );

      expect(light.status, StudentVisualStatus.aman);
      expect(light.label, 'Aman');
      expect(light.isEvaluated, isTrue);
      expect(light.accentColor, const Color(0xFF4F8A63));
      expect(light.softBackground, const Color(0xFFEAF4EC));
      expect(light.foregroundColor, const Color(0xFF28563A));

      expect(dark.status, StudentVisualStatus.aman);
      expect(dark.label, 'Aman');
      expect(dark.accentColor, const Color(0xFF69A67E));
      expect(dark.softBackground, const Color(0xFF1A2B21));
      expect(dark.foregroundColor, const Color(0xFFBBE2C8));
    });

    test(
      'maps PriorityCategory.medium to Warm Amber Perlu Diperhatikan tokens',
      () {
        final light = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.medium,
          brightness: Brightness.light,
        );
        final dark = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.medium,
          brightness: Brightness.dark,
        );

        expect(light.status, StudentVisualStatus.perluDiperhatikan);
        expect(light.label, 'Perlu Diperhatikan');
        expect(light.accentColor, const Color(0xFFC18A24));
        expect(light.softBackground, const Color(0xFFFFF4DB));
        expect(light.foregroundColor, const Color(0xFF795515));

        expect(dark.status, StudentVisualStatus.perluDiperhatikan);
        expect(dark.accentColor, const Color(0xFFDAA646));
        expect(dark.softBackground, const Color(0xFF2D2414));
        expect(dark.foregroundColor, const Color(0xFFF5D896));
      },
    );

    test(
      'maps PriorityCategory.high to Refined Rose Prioritas Tinggi tokens',
      () {
        final light = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.high,
          brightness: Brightness.light,
        );
        final dark = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.high,
          brightness: Brightness.dark,
        );

        expect(light.status, StudentVisualStatus.prioritasTinggi);
        expect(light.label, 'Prioritas Tinggi');
        expect(light.accentColor, const Color(0xFFC45B63));
        expect(light.softBackground, const Color(0xFFFCEBED));
        expect(light.foregroundColor, const Color(0xFF87343B));

        expect(dark.status, StudentVisualStatus.prioritasTinggi);
        expect(dark.accentColor, const Color(0xFFDA777F));
        expect(dark.softBackground, const Color(0xFF301C1F));
        expect(dark.foregroundColor, const Color(0xFFF4BFC4));
      },
    );

    test('renders incomplete data and Fuzzy failures as Neutral Gray, never Aman/green', () {
      final incomplete = StudentStatusColorMapper.fromPriority(
        category: null,
        brightness: Brightness.light,
        hasIncompleteData: true,
      );
      final incompleteDark = StudentStatusColorMapper.fromPriority(
        category: null,
        brightness: Brightness.dark,
        hasIncompleteData: true,
      );
      final unanalyzed = StudentStatusColorMapper.fromPriority(
        category: null,
        brightness: Brightness.light,
      );
      final failedEvenWithCategory = StudentStatusColorMapper.fromPriority(
        category: PriorityCategory.low,
        brightness: Brightness.light,
        evaluationFailed: true,
      );

      expect(incomplete.status, StudentVisualStatus.dataBelumLengkap);
      expect(incomplete.label, 'Data Belum Lengkap');
      expect(incomplete.isEvaluated, isFalse);
      expect(incomplete.accentColor, const Color(0xFF777D85));
      expect(incomplete.softBackground, const Color(0xFFEFF0F2));
      expect(incomplete.foregroundColor, const Color(0xFF454A50));

      expect(incompleteDark.accentColor, const Color(0xFF9AA0A8));
      expect(incompleteDark.softBackground, const Color(0xFF272A2E));
      expect(incompleteDark.foregroundColor, const Color(0xFFCFD4DA));

      expect(unanalyzed.status, StudentVisualStatus.belumDianalisis);
      expect(unanalyzed.label, 'Belum Dapat Dianalisis');
      expect(unanalyzed.shortLabel, 'Belum Dianalisis');
      expect(unanalyzed.isEvaluated, isFalse);

      expect(
        failedEvenWithCategory.status,
        StudentVisualStatus.belumDianalisis,
      );
      expect(failedEvenWithCategory.label, 'Belum Dapat Dianalisis');
      expect(failedEvenWithCategory.isEvaluated, isFalse);
      expect(
        failedEvenWithCategory.softBackground,
        isNot(const Color(0xFFEAF4EC)),
      );
    });

    test(
      'resolves high-contrast FilterChip label colors in Light and Dark themes',
      () {
        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          final chipTheme = theme.chipTheme;
          final labelStyle = chipTheme.labelStyle;
          expect(labelStyle, isNotNull);

          final selectedTextStyle = WidgetStateProperty.resolveAs<TextStyle?>(
            labelStyle,
            {WidgetState.selected},
          );
          final unselectedTextStyle = WidgetStateProperty.resolveAs<TextStyle?>(
            labelStyle,
            <WidgetState>{},
          );
          final selectedFill = chipTheme.color?.resolve({WidgetState.selected});
          final unselectedFill = chipTheme.color?.resolve(<WidgetState>{});

          expect(selectedFill, theme.colorScheme.primary);
          expect(unselectedFill, theme.cardTheme.color);
          expect(selectedTextStyle?.color, theme.colorScheme.onPrimary);
          expect(selectedTextStyle?.color, isNot(selectedFill));
          expect(unselectedTextStyle?.color, theme.colorScheme.onSurface);
          expect(unselectedTextStyle?.color, isNot(unselectedFill));
        }
      },
    );
  });
}
