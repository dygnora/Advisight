import 'package:flutter/material.dart';

import '../config/app_environment_config.dart';
import '../theme/advisight_colors.dart';

/// Displays an explicit banner indicating development/testing access mode
/// so users never mistake unscoped data for production PA-restricted data.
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

    if (environmentConfig.isProduction && isAdvisorScoped) {
      return const SizedBox.shrink();
    }

    final isBlockedProd = environmentConfig.isProduction && !isAdvisorScoped;
    final scheme = theme.colorScheme;
    final tintColor = isBlockedProd ? scheme.error : colors.brandSecondary;
    final bgColor = isBlockedProd
        ? scheme.errorContainer
        : colors.surfaceSubtle;
    final borderColor = isBlockedProd
        ? scheme.error.withValues(alpha: 0.45)
        : colors.cardBorder;
    final icon = isBlockedProd
        ? Icons.gpp_bad_outlined
        : Icons.developer_mode_outlined;
    final title = isBlockedProd
        ? 'Mode Produksi Diblokir (Fail-Closed)'
        : 'Mode Pengembangan (Opsi B — Pengujian)';
    final description = isBlockedProd
        ? 'Pembatasan akses mahasiswa per Dosen PA belum dikonfigurasi pada database. Akses daftar mahasiswa dinonaktifkan demi keamanan data.'
        : 'Mode Admin-only (read-only) tanpa RLS PA di database. Pembatasan di aplikasi bukan proteksi RLS server.';

    return Semantics(
      label: '$title: $description',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: tintColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isBlockedProd
                          ? scheme.onErrorContainer
                          : tintColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isBlockedProd
                          ? scheme.onErrorContainer
                          : theme.colorScheme.onSurface,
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
