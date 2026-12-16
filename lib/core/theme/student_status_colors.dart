import 'package:flutter/material.dart';

import '../../features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';

/// Semantic visual states derived strictly from domain [PriorityCategory] and
/// data completeness/evaluation availability — never fabricated thresholds.
enum StudentVisualStatus {
  aman,
  perluDiperhatikan,
  prioritasTinggi,
  dataBelumLengkap,
  belumDianalisis,
}

/// Centralized muted color & text token set for contextual student surfaces.
@immutable
class StudentStatusVisual {
  const StudentStatusVisual({
    required this.status,
    required this.label,
    required this.shortLabel,
    required this.accentColor,
    required this.softBackground,
    required this.foregroundColor,
    required this.borderColor,
    required this.icon,
  });

  final StudentVisualStatus status;
  final String label;
  final String shortLabel;
  final Color accentColor;
  final Color softBackground;
  final Color foregroundColor;
  final Color borderColor;
  final IconData icon;

  bool get isEvaluated =>
      status == StudentVisualStatus.aman ||
      status == StudentVisualStatus.perluDiperhatikan ||
      status == StudentVisualStatus.prioritasTinggi;
}

/// Maps Fuzzy Tsukamoto [PriorityCategory] (3 domain tiers) and missing/failed
/// states into muted, desaturated status colors for UI consistency.
///
/// Design palette reference tokens:
/// - Aman (`low`): Sage Green `#718B78` / `#EDF2ED`
/// - Perlu Diperhatikan (`medium`): Muted Yellow `#B39A60` / `#F5F1E7`
/// - Prioritas Tinggi (`high`): Muted Rose `#A96F70` / `#F4EAEA`
/// - Neutral (`null` / incomplete / failed): Monochrome Gray `#555555` / `#EEEEEC`
class StudentStatusColorMapper {
  const StudentStatusColorMapper._();

  static StudentStatusVisual fromPriority({
    required PriorityCategory? category,
    required Brightness brightness,
    bool hasIncompleteData = false,
    bool evaluationFailed = false,
  }) {
    final isDark = brightness == Brightness.dark;

    if (category == null || evaluationFailed) {
      return StudentStatusVisual(
        status: hasIncompleteData
            ? StudentVisualStatus.dataBelumLengkap
            : StudentVisualStatus.belumDianalisis,
        label: hasIncompleteData
            ? 'Data Belum Lengkap'
            : 'Belum Dapat Dianalisis',
        shortLabel: hasIncompleteData
            ? 'Data Belum Lengkap'
            : 'Belum Dianalisis',
        accentColor: isDark ? const Color(0xFF8C8C88) : const Color(0xFFA1A19D),
        softBackground: isDark
            ? const Color(0xFF242424)
            : const Color(0xFFEEEEEC),
        foregroundColor: isDark
            ? const Color(0xFFD2D2CE)
            : const Color(0xFF555555),
        borderColor: isDark ? const Color(0xFF3A3A38) : const Color(0xFFE2E2DF),
        icon: Icons.hourglass_bottom_rounded,
      );
    }

    return switch (category) {
      PriorityCategory.low => StudentStatusVisual(
        status: StudentVisualStatus.aman,
        label: 'Aman',
        shortLabel: 'Aman',
        accentColor: isDark ? const Color(0xFF8AA490) : const Color(0xFF718B78),
        softBackground: isDark
            ? const Color(0xFF1D2720)
            : const Color(0xFFEDF2ED),
        foregroundColor: isDark
            ? const Color(0xFFBFD4C4)
            : const Color(0xFF364F3E),
        borderColor: isDark ? const Color(0xFF35473A) : const Color(0xFFC5D6C9),
        icon: Icons.check_circle_outline_rounded,
      ),
      PriorityCategory.medium => StudentStatusVisual(
        status: StudentVisualStatus.perluDiperhatikan,
        label: 'Perlu Diperhatikan',
        shortLabel: 'Perlu Diperhatikan',
        accentColor: isDark ? const Color(0xFFC7AF76) : const Color(0xFFB39A60),
        softBackground: isDark
            ? const Color(0xFF272217)
            : const Color(0xFFF5F1E7),
        foregroundColor: isDark
            ? const Color(0xFFE2CFA0)
            : const Color(0xFF6B5726),
        borderColor: isDark ? const Color(0xFF473F2B) : const Color(0xFFDDD3B8),
        icon: Icons.visibility_outlined,
      ),
      PriorityCategory.high => StudentStatusVisual(
        status: StudentVisualStatus.prioritasTinggi,
        label: 'Prioritas Tinggi',
        shortLabel: 'Prioritas Tinggi',
        accentColor: isDark ? const Color(0xFFC48A8B) : const Color(0xFFA96F70),
        softBackground: isDark
            ? const Color(0xFF2B1E1F)
            : const Color(0xFFF4EAEA),
        foregroundColor: isDark
            ? const Color(0xFFE6BCBD)
            : const Color(0xFF733F40),
        borderColor: isDark ? const Color(0xFF4F3435) : const Color(0xFFDDC1C2),
        icon: Icons.priority_high_rounded,
      ),
    };
  }
}
