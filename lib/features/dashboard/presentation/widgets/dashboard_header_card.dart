import 'package:flutter/material.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/domain/entities/advisor_profile.dart';

/// Personalized header card welcoming the authenticated Dosen PA with role
/// identity, environment mode, and current date context.
class DashboardHeaderCard extends StatelessWidget {
  const DashboardHeaderCard({
    super.key,
    required this.advisor,
    required this.environmentConfig,
    this.now,
  });

  final AdvisorProfile advisor;
  final AppEnvironmentConfig environmentConfig;
  final DateTime? now;

  static String _formatIndonesianDate(DateTime dt) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = dt.toLocal();
    final dayName = days[(local.weekday - 1).clamp(0, 6)];
    final monthName = months[(local.month - 1).clamp(0, 11)];
    return '$dayName, ${local.day} $monthName ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final currentDate = _formatIndonesianDate(now ?? DateTime.now());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(
                  label: advisor.displayRoleLabel,
                  color: colors.brandPrimary,
                  icon: Icons.badge_outlined,
                ),
                StatusBadge(
                  label: environmentConfig.environment.label,
                  color: colors.brandSecondary,
                  backgroundColor: colors.surfaceSubtle,
                  borderColor: colors.cardBorder,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      currentDate,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Selamat datang, ${advisor.fullName}',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Ringkasan ini membantu Anda memantau kelengkapan data akademik, '
              'prioritas pendampingan, dan indikasi tindak lanjut bagi mahasiswa.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
