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
    final tintColor = isBlockedProd
        ? colors.priorityHigh
        : colors.incompleteWarning;
    final icon = isBlockedProd
        ? Icons.gpp_bad_outlined
        : Icons.developer_mode_outlined;
    final title = isBlockedProd
        ? 'Mode Produksi Diblokir (Fail-Closed)'
        : 'Mode Pengembangan (Opsi B — Pengujian)';
    final description = isBlockedProd
        ? 'Pembatasan akses mahasiswa per Dosen PA belum dikonfigurasi pada database. Akses daftar mahasiswa dinonaktifkan demi keamanan data.'
        : 'Menampilkan mode pengembangan tanpa pembatasan relasi Dosen PA–mahasiswa. Data ini bukan akses produksi yang telah dibatasi per Dosen PA.';

    return Semantics(
      label: '$title: $description',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tintColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tintColor.withValues(alpha: 0.35)),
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
                      color: tintColor,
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
