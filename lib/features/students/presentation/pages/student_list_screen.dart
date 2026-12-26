import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../academic_analysis/presentation/providers/academic_analysis_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../data/policies/student_access_policy_impl.dart';
import '../../domain/services/student_directory_filter_service.dart';
import '../providers/student_directory_providers.dart';
import '../providers/student_providers.dart';
import '../widgets/student_directory_card.dart';
import '../widgets/student_list_skeleton_view.dart';
import '../widgets/student_search_filter_bar.dart';
import 'student_detail_screen.dart';

/// Academic Advisor (Dosen PA) Student Directory with instant search (name/NIM),
/// 5 independent filters, readiness clarity, and navigation to [StudentDetailScreen].
class StudentListScreen extends ConsumerWidget {
  const StudentListScreen({super.key});

  String _safeErrorMessage(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Data mahasiswa belum dapat dimuat saat ini. Periksa koneksi atau coba muat ulang.';
  }

  void _openDetail(
    BuildContext context,
    WidgetRef ref,
    StudentDirectoryEntry entry,
  ) {
    ref
        .read(selectedStudentIdProvider.notifier)
        .select(entry.profile.respondentId);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentDetailScreen(
          studentId: entry.profile.respondentId,
          initialProfile: entry.profile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);

    return advisorAsync.when(
      loading: () =>
          const LoadingStateView(message: 'Memeriksa hak akses Dosen PA...'),
      error: (err, _) => ErrorStateView(
        title: err is AuthorizationFailure
            ? 'Akses Akademiku Ditolak'
            : 'Gagal Memeriksa Profil Dosen PA',
        message: _safeErrorMessage(err),
        retryLabel: err is AuthorizationFailure ? 'Keluar' : 'Coba Lagi',
        onRetry: err is AuthorizationFailure
            ? () => ref.read(signOutAdvisorUseCaseProvider).call()
            : () => ref.invalidate(currentAdvisorProvider),
      ),
      data: (advisor) {
        if (advisor == null) {
          return const ErrorStateView(
            title: 'Profil Dosen PA Tidak Tersedia',
            message:
                'Pastikan Anda masuk menggunakan akun Dosen PA yang terdaftar.',
          );
        }

        if (advisor.isStudent) {
          return const ErrorStateView(
            icon: Icons.lock_outline_rounded,
            title: 'Akses Direktori Dibatasi',
            message:
                'Direktori seluruh mahasiswa tidak tersedia untuk akun Mahasiswa.',
          );
        }

        try {
          policy.ensureAuthorized(advisor);
        } on AuthorizationException catch (e) {
          return ListView(
            padding: const EdgeInsets.all(AppConstants.spacingMd),
            children: [
              EnvironmentModeBanner(
                environmentConfig: envConfig,
                isAdvisorScoped: !advisor.isAdmin,
              ),
              const SizedBox(height: 16),
              ErrorStateView(
                icon: Icons.lock_outline_rounded,
                title: 'Akses Data Mahasiswa Diblokir',
                message: e.message,
              ),
            ],
          );
        }

        final directoryAsync = ref.watch(studentDirectoryResultProvider);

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

            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(studentAcademicProfilesProvider);
                await ref
                    .read(studentAcademicProfilesProvider.future)
                    .then<void>((_) {}, onError: (_, _) {});
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  AppConstants.spacingMd,
                  horizontalPadding,
                  AppConstants.spacingLg,
                ),
                children: [
                  EnvironmentModeBanner(
                    environmentConfig: envConfig,
                    isAdvisorScoped: !advisor.isAdmin,
                  ),
                  const SizedBox(height: 14),
                  directoryAsync.when(
                    loading: () => const StudentListSkeletonView(),
                    error: (err, _) => ErrorStateView(
                      title: 'Gagal Memuat Daftar Mahasiswa',
                      message: _safeErrorMessage(err),
                      onRetry: () =>
                          ref.invalidate(studentAcademicProfilesProvider),
                    ),
                    data: (result) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StudentSearchFilterBar(
                          countsByFilter: result.countsByFilter,
                          activeFilter: result.activeFilter,
                        ),
                        const SizedBox(height: 12),
                        _buildResultStatusLine(context, result),
                        const SizedBox(height: 10),
                        if (result.totalCount == 0)
                          const Card(
                            child: EmptyStateView(
                              icon: Icons.groups_outlined,
                              title: 'Belum Ada Data Mahasiswa',
                              subtitle: 'Belum terdapat responden mahasiswa pada sumber data AkademikQ saat ini.',
                            ),
                          )
                        else if (result.activeFilter ==
                                StudentDirectoryFilter.needsAttention &&
                            !result.hasAnyEvaluatedFuzzy)
                          Card(
                            child: EmptyStateView(
                              icon: Icons.pending_actions_rounded,
                              title: 'Evaluasi Prioritas Belum Dilakukan',
                              subtitle: 'Filter Perlu Pendampingan hanya menampilkan mahasiswa dengan hasil analisis prioritas tinggi atau perlu diperhatikan. Silakan jalankan perhitungan ringkasan prioritas dari Dashboard terlebih dahulu.',
                              actionLabel: 'Buka Dashboard',
                              onAction: () => ref
                                  .read(shellTabIndexProvider.notifier)
                                  .setTab(ShellTabs.dashboard),
                            ),
                          )
                        else if (result.entries.isEmpty)
                          Card(
                            child: EmptyStateView(
                              icon: Icons.search_off_rounded,
                              title: 'Mahasiswa Tidak Ditemukan',
                              subtitle: 'Tidak ada mahasiswa yang cocok dengan kata kunci atau filter yang dipilih.',
                              actionLabel: 'Reset Pencarian & Filter',
                              onAction: () {
                                ref
                                    .read(studentSearchQueryProvider.notifier)
                                    .clear();
                                ref
                                    .read(
                                      studentDirectoryFilterProvider.notifier,
                                    )
                                    .reset();
                              },
                            ),
                          )
                        else
                          _DirectoryEntriesGrid(
                            isWide: isWide,
                            entries: result.entries,
                            onSelect: (entry) =>
                                _openDetail(context, ref, entry),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildResultStatusLine(
    BuildContext context,
    StudentDirectoryResult result,
  ) {
    final theme = Theme.of(context);
    return Text(
      'Menampilkan ${result.entries.length} dari ${result.totalCount} mahasiswa terdata',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _DirectoryEntriesGrid extends StatelessWidget {
  const _DirectoryEntriesGrid({
    required this.isWide,
    required this.entries,
    required this.onSelect,
  });

  final bool isWide;
  final List<StudentDirectoryEntry> entries;
  final void Function(StudentDirectoryEntry entry) onSelect;

  @override
  Widget build(BuildContext context) {
    if (!isWide) {
      return Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            StudentDirectoryCard(
              entry: entries[i],
              onTap: () => onSelect(entries[i]),
            ),
            if (i < entries.length - 1) const SizedBox(height: 10),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final cardWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final entry in entries)
              SizedBox(
                width: cardWidth,
                child: StudentDirectoryCard(
                  entry: entry,
                  onTap: () => onSelect(entry),
                ),
              ),
          ],
        );
      },
    );
  }
}
