import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/login_timeout_settings_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../academic_analysis/presentation/pages/technical_diagnostics_screen.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

/// Academic Advisor (Dosen PA) profile, environment info, appearance, and logout.
class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Sesi Dosen Pembimbing Akademik akan diakhiri pada perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(signOutAdvisorUseCaseProvider).call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: advisorAsync.when(
                  loading: () => const LoadingStateView(
                    message: 'Memuat profil Dosen PA...',
                  ),
                  error: (err, _) => ErrorStateView(
                    title: 'Profil Tidak Dapat Dimuat',
                    message: err.toString(),
                    onRetry: () => ref.invalidate(currentAdvisorProvider),
                  ),
                  data: (advisor) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: colors.brandPrimary.withValues(
                          alpha: 0.12,
                        ),
                        child: Text(
                          (advisor != null && advisor.fullName.isNotEmpty)
                              ? advisor.fullName[0].toUpperCase()
                              : 'PA',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: colors.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              advisor?.fullName ??
                                  AppConstants.advisorShortRoleDisplay,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (advisor?.email != null &&
                                advisor!.email!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                advisor.email!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            StatusBadge(
                              label:
                                  advisor?.displayRoleLabel ??
                                  AppConstants.advisorRoleDisplay,
                              color: colors.brandPrimary,
                              backgroundColor: colors.surfaceSubtle,
                              borderColor: colors.cardBorder,
                              icon: Icons.verified_user_outlined,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Mode Akses & Keamanan',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            EnvironmentModeBanner(
              environmentConfig: envConfig,
              isAdvisorScoped: !(advisorAsync.asData?.value?.isAdmin ?? false),
            ),
            const SizedBox(height: 12),
            const LoginTimeoutSettingsCard(),
            const SizedBox(height: 16),
            Text(
              'Tampilan Aplikasi',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: SwitchListTile(
                secondary: Icon(
                  isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                ),
                title: const Text('Mode Gelap (Dark Mode)'),
                subtitle: Text(
                  isDark
                      ? 'Tampilan gelap aktif untuk kenyamanan membaca'
                      : 'Tampilan terang aktif',
                ),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.appTagline,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => _confirmSignOut(context, ref),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                side: BorderSide(
                  color: theme.colorScheme.error.withValues(alpha: 0.45),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari Akun'),
            ),
            if (envConfig.isDevelopment &&
                advisorAsync.asData?.value?.isAdmin == true) ...[
              const SizedBox(height: 20),
              Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TechnicalDiagnosticsScreen(),
                      ),
                    );
                  },
                  child: Text(
                    'Diagnostik Teknis Internal (Dev)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.mutedIcon,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
