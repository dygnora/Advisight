import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../students/data/policies/student_access_policy_impl.dart';

/// Phase 3 Dashboard foundation view for Dosen PA.
///
/// Does not display dummy academic figures. Academic data aggregation and
/// Parallel Inference metrics will be wired in FASE 4–5.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return advisorAsync.when(
      loading: () => const LoadingStateView(
        message: 'Memuat profil Dosen Pembimbing Akademik...',
      ),
      error: (err, _) => ErrorStateView(
        title: 'Gagal Memuat Profil Dosen PA',
        message: err.toString(),
        onRetry: () => ref.invalidate(currentAdvisorProvider),
      ),
      data: (advisor) {
        if (advisor == null) {
          return ErrorStateView(
            title: 'Profil Dosen PA Tidak Ditemukan',
            message: 'Akun ini belum memiliki data pada tabel profil. Hubungi pengelola sistem.',
            retryLabel: 'Keluar',
            onRetry: () => ref.read(signOutAdvisorUseCaseProvider).call(),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 760;
            final horizontalPadding = isWide
                ? ((constraints.maxWidth - AppConstants.maxContentWidth).clamp(
                        32.0,
                        double.infinity,
                      )) /
                      2
                : AppConstants.spacingMd;

            return ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppConstants.spacingMd,
                horizontalPadding,
                AppConstants.spacingLg,
              ),
              children: [
                Card(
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
                              label: envConfig.environment.label,
                              color: envConfig.isDevelopment
                                  ? colors.incompleteWarning
                                  : colors.brandSecondary,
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
                          'Fondasi aplikasi Advisight telah aktif. Data akademik mahasiswa dari AkademikQ serta analisis paralel Fuzzy Tsukamoto dan Forward Chaining akan diintegrasikan pada fase berikutnya.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                EnvironmentModeBanner(
                  environmentConfig: envConfig,
                  isAdvisorScoped: policy.isAdvisorScoped,
                ),
                const SizedBox(height: 16),
                Text(
                  'Kesiapan Modul Platform',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _FoundationModuleCard(
                          icon: Icons.verified_user_outlined,
                          title: 'Autentikasi & Profil PA',
                          statusLabel: 'Aktif (Fase 3)',
                          statusColor: colors.priorityLow,
                          description: 'Sesi Supabase Auth, profil public.profiles, dan pemisahan environment aktif.',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _FoundationModuleCard(
                          icon: Icons.hub_outlined,
                          title: 'Integrasi Data & Engine',
                          statusLabel: 'Terjadwal Fase 4–5',
                          statusColor: colors.brandSecondary,
                          description: 'Pembacaan data AkademikQ, Fuzzy Tsukamoto, Forward Chaining, serta laporan terpadu.',
                        ),
                      ),
                    ],
                  )
                else ...[
                  _FoundationModuleCard(
                    icon: Icons.verified_user_outlined,
                    title: 'Autentikasi & Profil PA',
                    statusLabel: 'Aktif (Fase 3)',
                    statusColor: colors.priorityLow,
                    description: 'Sesi Supabase Auth, profil public.profiles, dan pemisahan environment aktif.',
                  ),
                  const SizedBox(height: 10),
                  _FoundationModuleCard(
                    icon: Icons.hub_outlined,
                    title: 'Integrasi Data & Engine',
                    statusLabel: 'Terjadwal Fase 4–5',
                    statusColor: colors.brandSecondary,
                    description: 'Pembacaan data AkademikQ, Fuzzy Tsukamoto, Forward Chaining, serta laporan terpadu.',
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _FoundationModuleCard extends StatelessWidget {
  const _FoundationModuleCard({
    required this.icon,
    required this.title,
    required this.statusLabel,
    required this.statusColor,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String statusLabel;
  final Color statusColor;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            StatusBadge(label: statusLabel, color: statusColor),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
