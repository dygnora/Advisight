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
/// states into a refined modern muted color palette for UI consistency.
///
/// Design palette reference tokens (Light Mode):
/// - Aman (`low`): Fresh Sage Green `#4F8A63` / `#EAF4EC` / `#28563A`
/// - Perlu Diperhatikan (`medium`): Warm Amber `#C18A24` / `#FFF4DB` / `#795515`
/// - Prioritas Tinggi (`high`): Refined Rose `#C45B63` / `#FCEBED` / `#87343B`
/// - Neutral (`null` / incomplete / unanalyzed): Neutral Gray `#777D85` / `#EFF0F2` / `#454A50`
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
        accentColor: isDark ? const Color(0xFF9AA0A8) : const Color(0xFF777D85),
        softBackground: isDark
            ? const Color(0xFF272A2E)
            : const Color(0xFFEFF0F2),
        foregroundColor: isDark
            ? const Color(0xFFCFD4DA)
            : const Color(0xFF454A50),
        borderColor: isDark ? const Color(0xFF3F444B) : const Color(0xFFD6D9DD),
        icon: hasIncompleteData
            ? Icons.hourglass_bottom_rounded
            : (evaluationFailed
                  ? Icons.error_outline_rounded
                  : Icons.pending_outlined),
      );
    }

    return switch (category) {
      PriorityCategory.low => StudentStatusVisual(
        status: StudentVisualStatus.aman,
        label: 'Aman',
        shortLabel: 'Aman',
        accentColor: isDark ? const Color(0xFF69A67E) : const Color(0xFF4F8A63),
        softBackground: isDark
            ? const Color(0xFF1A2B21)
            : const Color(0xFFEAF4EC),
        foregroundColor: isDark
            ? const Color(0xFFBBE2C8)
            : const Color(0xFF28563A),
        borderColor: isDark ? const Color(0xFF31543E) : const Color(0xFFBBDAC3),
        icon: Icons.check_circle_outline_rounded,
      ),
      PriorityCategory.medium => StudentStatusVisual(
        status: StudentVisualStatus.perluDiperhatikan,
        label: 'Perlu Diperhatikan',
        shortLabel: 'Perlu Diperhatikan',
        accentColor: isDark ? const Color(0xFFDAA646) : const Color(0xFFC18A24),
        softBackground: isDark
            ? const Color(0xFF2D2414)
            : const Color(0xFFFFF4DB),
        foregroundColor: isDark
            ? const Color(0xFFF5D896)
            : const Color(0xFF795515),
        borderColor: isDark ? const Color(0xFF5E4820) : const Color(0xFFEBD39D),
        icon: Icons.visibility_outlined,
      ),
      PriorityCategory.high => StudentStatusVisual(
        status: StudentVisualStatus.prioritasTinggi,
        label: 'Prioritas Tinggi',
        shortLabel: 'Prioritas Tinggi',
        accentColor: isDark ? const Color(0xFFDA777F) : const Color(0xFFC45B63),
        softBackground: isDark
            ? const Color(0xFF301C1F)
            : const Color(0xFFFCEBED),
        foregroundColor: isDark
            ? const Color(0xFFF4BFC4)
            : const Color(0xFF87343B),
        borderColor: isDark ? const Color(0xFF643439) : const Color(0xFFEDC0C4),
        icon: Icons.priority_high_rounded,
      ),
    };
  }
}
