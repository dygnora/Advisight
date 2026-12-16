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

    test('maps PriorityCategory.low to muted Sage Green Aman tokens', () {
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
      expect(light.accentColor, const Color(0xFF718B78));
      expect(light.softBackground, const Color(0xFFEDF2ED));

      expect(dark.status, StudentVisualStatus.aman);
      expect(dark.label, 'Aman');
      expect(dark.softBackground, const Color(0xFF1D2720));
    });

    test(
      'maps PriorityCategory.medium to muted Yellow Perlu Diperhatikan tokens',
      () {
        final light = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.medium,
          brightness: Brightness.light,
        );
        expect(light.status, StudentVisualStatus.perluDiperhatikan);
        expect(light.label, 'Perlu Diperhatikan');
        expect(light.accentColor, const Color(0xFFB39A60));
        expect(light.softBackground, const Color(0xFFF5F1E7));
      },
    );

    test(
      'maps PriorityCategory.high to muted Rose Prioritas Tinggi tokens',
      () {
        final light = StudentStatusColorMapper.fromPriority(
          category: PriorityCategory.high,
          brightness: Brightness.light,
        );
        expect(light.status, StudentVisualStatus.prioritasTinggi);
        expect(light.label, 'Prioritas Tinggi');
        expect(light.accentColor, const Color(0xFFA96F70));
        expect(light.softBackground, const Color(0xFFF4EAEA));
      },
    );

    test('renders incomplete data and Fuzzy failures as Neutral Gray, never Aman/green', () {
      final incomplete = StudentStatusColorMapper.fromPriority(
        category: null,
        brightness: Brightness.light,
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
      expect(incomplete.softBackground, const Color(0xFFEEEEEC));
      expect(incomplete.foregroundColor, const Color(0xFF555555));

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
        isNot(const Color(0xFFEDF2ED)),
      );
    });
  });
}
