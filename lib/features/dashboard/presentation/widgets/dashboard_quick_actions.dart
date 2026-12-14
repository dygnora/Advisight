import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';

/// Working Quick Actions row/wrap giving Dosen PA immediate access to
/// Student List, Priority Attention view, and PA Profile.
class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({
    super.key,
    required this.onOpenStudentList,
    required this.onOpenAttentionStudents,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenStudentList;
  final VoidCallback onOpenAttentionStudents;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final colors = context.advisightColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 640;
        final items = [
          _QuickActionTile(
            icon: Icons.people_alt_outlined,
            title: 'Daftar Mahasiswa',
            subtitle: 'Telusuri kelengkapan & kondisi akademik',
            color: colors.brandPrimary,
            onTap: onOpenStudentList,
          ),
          _QuickActionTile(
            icon: Icons.priority_high_rounded,
            title: 'Perlu Pendampingan',
            subtitle: 'Fokus ke prioritas tinggi & sedang',
            color: colors.priorityHigh,
            onTap: onOpenAttentionStudents,
          ),
          _QuickActionTile(
            icon: Icons.person_outline_rounded,
            title: 'Profil Dosen PA',
            subtitle: 'Pengaturan tampilan, akses, & keluar',
            color: colors.brandSecondary,
            onTap: onOpenProfile,
          ),
        ];

        if (isWide) {
          return Row(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                Expanded(child: items[i]),
                if (i < items.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }

        return Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              items[i],
              if (i < items.length - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
