import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/policies/student_access_policy_impl.dart';

/// Phase 3 Student List foundation placeholder.
///
/// Validates [StudentAccessPolicy] (failing closed in production if
/// `AssignedAdvisorPolicy` is not yet configured) without querying
/// student academic records until FASE 4.
class StudentListScreen extends ConsumerWidget {
  const StudentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);

    return advisorAsync.when(
      loading: () =>
          const LoadingStateView(message: 'Memeriksa hak akses Dosen PA...'),
      error: (err, _) => ErrorStateView(
        title: 'Gagal Memeriksa Profil Dosen PA',
        message: err.toString(),
        onRetry: () => ref.invalidate(currentAdvisorProvider),
      ),
      data: (advisor) {
        if (advisor == null) {
          return const ErrorStateView(
            title: 'Profil Dosen PA Tidak Tersedia',
            message:
                'Pastikan Anda masuk menggunakan akun Dosen PA yang terdaftar.',
          );
        }

        try {
          policy.ensureAuthorized(advisor);
        } on AuthorizationException catch (e) {
          return LayoutBuilder(
            builder: (context, constraints) {
              return ListView(
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                children: [
                  EnvironmentModeBanner(
                    environmentConfig: envConfig,
                    isAdvisorScoped: policy.isAdvisorScoped,
                  ),
                  const SizedBox(height: 16),
                  ErrorStateView(
                    icon: Icons.lock_outline_rounded,
                    title: 'Akses Data Mahasiswa Diblokir',
                    message: e.message,
                  ),
                ],
              );
            },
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
                EnvironmentModeBanner(
                  environmentConfig: envConfig,
                  isAdvisorScoped: policy.isAdvisorScoped,
                ),
                const SizedBox(height: 16),
                const Card(
                  child: EmptyStateView(
                    icon: Icons.people_outline_rounded,
                    title: 'Modul Daftar Mahasiswa (Tahap Berikutnya)',
                    subtitle: 'Integrasi data mahasiswa dari AkademikQ akan diaktifkan pada FASE 4–5 tanpa pencarian NIM autentikasi dan tanpa data simulasi.',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
