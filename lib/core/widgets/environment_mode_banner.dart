import 'package:flutter/material.dart';

import '../config/app_environment_config.dart';
import '../theme/advisight_colors.dart';

/// Displays a subtle environment/access mode banner in development mode while
/// keeping production mode clean when role-based access is active.
class EnvironmentModeBanner extends StatelessWidget {
  const EnvironmentModeBanner({
    super.key,
    required this.environmentConfig,
    required this.isAdvisorScoped,
  });

  final AppEnvironmentConfig environmentConfig;
  final bool isAdvisorScoped;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    if (environmentConfig.isProduction) {
      return const SizedBox.shrink();
    }

    final title = isAdvisorScoped
        ? 'Mode Pengembangan (Akses Terbatasi Role)'
        : 'Mode Pengembangan (Pengujian Multi-Role)';
    final description = isAdvisorScoped
        ? 'Data difilter pada client sesuai role/penugasan. Pengamanan backend penuh diterapkan pada FASE 4 (RLS Supabase).'
        : 'Akun Admin dalam mode pengembangan. Pengamanan RLS multi-role pada database production diterapkan pada FASE 4.';

    return Semantics(
      label: '$title: $description',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.cardBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.developer_mode_outlined,
              size: 20,
              color: colors.brandSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.brandSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
