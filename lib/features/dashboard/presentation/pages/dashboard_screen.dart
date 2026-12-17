import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../academic_analysis/presentation/providers/academic_analysis_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/data/policies/student_access_policy_impl.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/presentation/pages/student_detail_screen.dart';
import '../../../students/presentation/providers/student_directory_providers.dart';
import '../../../students/presentation/providers/student_providers.dart';
import '../../domain/entities/dashboard_summary.dart';
import '../providers/dashboard_providers.dart';
import '../widgets/dashboard_header_card.dart';
import '../widgets/dashboard_quick_actions.dart';
import '../widgets/dashboard_skeleton_view.dart';
import '../widgets/priority_distribution_card.dart';
import '../widgets/student_preview_card.dart';
import '../widgets/summary_stat_card.dart';

/// Academic Advisor (Dosen PA) Dashboard displaying real student data metrics,
/// independent readiness states, Fuzzy Tsukamoto priority overview, and
/// actionable navigation shortcuts without fabricated statistics.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _safeErrorMessage(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Data akademik belum dapat dimuat saat ini. Periksa koneksi atau coba muat ulang.';
  }

  void _navigateToStudents(
    WidgetRef ref, {
    StudentListFilterIntent filter = StudentListFilterIntent.all,
  }) {
    ref.read(studentListFilterIntentProvider.notifier).setIntent(filter);
    ref.read(studentDirectoryFilterProvider.notifier).applyIntent(filter);
    ref.read(shellTabIndexProvider.notifier).setTab(ShellTabs.students);
  }

  void _openStudentDetail(
    BuildContext context,
    WidgetRef ref,
    StudentAttentionPreview preview,
  ) {
    ref
        .read(selectedStudentIdProvider.notifier)
        .select(preview.profile.respondentId);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentDetailScreen(
          studentId: preview.profile.respondentId,
          initialProfile: preview.profile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);
    final colors = context.advisightColors;

    return advisorAsync.when(
      loading: () => const LoadingStateView(
        message: 'Memuat profil Dosen Pembimbing Akademik...',
      ),
      error: (err, _) => ErrorStateView(
        title: err is AuthorizationFailure
            ? 'Akses Advisight Ditolak'
            : 'Gagal Memuat Profil Dosen PA',
        message: _safeErrorMessage(err),
        retryLabel: err is AuthorizationFailure ? 'Keluar' : 'Coba Lagi',
        onRetry: err is AuthorizationFailure
            ? () => ref.read(signOutAdvisorUseCaseProvider).call()
            : () => ref.invalidate(currentAdvisorProvider),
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

        // Enforce StudentAccessPolicy synchronously before touching student data
        // so fail-closed production mode never queries Supabase.
        AuthorizationException? authorizationBlock;
        try {
          policy.ensureAuthorized(advisor);
        } on AuthorizationException catch (e) {
          authorizationBlock = e;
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

            final listContent = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppConstants.spacingMd,
                horizontalPadding,
                AppConstants.spacingLg,
              ),
              children: [
                DashboardHeaderCard(
                  advisor: advisor,
                  environmentConfig: envConfig,
                ),
                const SizedBox(height: 12),
                EnvironmentModeBanner(
                  environmentConfig: envConfig,
                  isAdvisorScoped: policy.isAdvisorScoped,
                ),
                const SizedBox(height: 18),
                if (authorizationBlock != null) ...[
                  ErrorStateView(
                    icon: Icons.lock_outline_rounded,
                    title: 'Akses Ringkasan Mahasiswa Diblokir',
                    message: authorizationBlock.message,
                  ),
                ] else ...[
                  _DashboardDataContent(
                    isWide: isWide,
                    isAdvisorScoped: policy.isAdvisorScoped,
                    colors: colors,
                    safeErrorMapper: _safeErrorMessage,
                    onNavigateToStudents: (filter) =>
                        _navigateToStudents(ref, filter: filter),
                    onOpenStudentDetail: (preview) =>
                        _openStudentDetail(context, ref, preview),
                    onNavigateToProfile: () => ref
                        .read(shellTabIndexProvider.notifier)
                        .setTab(ShellTabs.profile),
                  ),
                ],
              ],
            );

            if (authorizationBlock != null) {
              return listContent;
            }

            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(studentAcademicProfilesProvider);
                await ref
                    .read(studentAcademicProfilesProvider.future)
                    .then<void>((_) {}, onError: (_, _) {});
              },
              child: listContent,
            );
          },
        );
      },
    );
  }
}

class _DashboardDataContent extends ConsumerWidget {
  const _DashboardDataContent({
    required this.isWide,
    required this.isAdvisorScoped,
    required this.colors,
    required this.safeErrorMapper,
    required this.onNavigateToStudents,
    required this.onOpenStudentDetail,
    required this.onNavigateToProfile,
  });

  final bool isWide;
  final bool isAdvisorScoped;
  final AdvisightColors colors;
  final String Function(Object error) safeErrorMapper;
  final void Function(StudentListFilterIntent filter) onNavigateToStudents;
  final void Function(StudentAttentionPreview preview) onOpenStudentDetail;
  final VoidCallback onNavigateToProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(studentAcademicProfilesProvider);
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final batchState = ref.watch(dashboardFuzzyBatchProvider);

    return summaryAsync.when(
      loading: () => const DashboardSkeletonView(),
      error: (err, _) => Card(
        child: ErrorStateView(
          title: 'Gagal Memuat Data Mahasiswa',
          message: safeErrorMapper(err),
          onRetry: () => ref.invalidate(studentAcademicProfilesProvider),
        ),
      ),
      data: (summary) {
        final rawStudents = profilesAsync.maybeWhen(
          data: (eval) => eval.records,
          orElse: () => const <StudentAcademicProfile>[],
        );

        void triggerBatch() {
          ref
              .read(dashboardFuzzyBatchProvider.notifier)
              .computePriorities(rawStudents);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: 'Ringkasan Statistik Akademik',
              subtitle: isAdvisorScoped
                  ? 'Berdasarkan mahasiswa dalam cakupan Dosen PA Anda'
                  : 'Berdasarkan seluruh data mahasiswa terdata (mode pengujian)',
            ),
            const SizedBox(height: 12),
            _StatsGrid(
              isWide: isWide,
              isAdvisorScoped: isAdvisorScoped,
              summary: summary,
              colors: colors,
              onOpenAllStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.all),
              onOpenIncompleteStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.incompleteData),
              onOpenAttentionStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.needsAttention),
            ),
            if (summary.incompleteDataCount > 0) ...[
              const SizedBox(height: 10),
              _IncompleteBreakdownStrip(summary: summary, colors: colors),
            ],
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Ringkasan Prioritas Pendampingan',
              subtitle: 'Gambaran kebutuhan pendampingan berdasarkan kondisi akademik',
            ),
            const SizedBox(height: 10),
            PriorityDistributionCard(
              summary: summary,
              batchErrorMessage: batchState.errorMessage,
              onComputePriorities: triggerBatch,
              onOpenStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.all),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Mahasiswa yang Perlu Perhatian',
              subtitle: 'Daftar mahasiswa dengan prioritas pendampingan tinggi atau perlu diperhatikan',
              trailing: summary.attentionStudents.isNotEmpty
                  ? TextButton(
                      onPressed: () => onNavigateToStudents(
                        StudentListFilterIntent.needsAttention,
                      ),
                      child: const Text('Lihat Semua'),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            _AttentionSection(
              isWide: isWide,
              summary: summary,
              onComputePriorities: triggerBatch,
              onOpenStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.all),
              onOpenStudentDetail: onOpenStudentDetail,
            ),
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Aksi Cepat Dosen PA',
              subtitle: 'Akses langsung ke fungsi utama pendampingan akademik',
            ),
            const SizedBox(height: 10),
            DashboardQuickActions(
              onOpenStudentList: () =>
                  onNavigateToStudents(StudentListFilterIntent.all),
              onOpenAttentionStudents: () =>
                  onNavigateToStudents(StudentListFilterIntent.needsAttention),
              onOpenProfile: onNavigateToProfile,
            ),
          ],
        );
      },
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.isWide,
    required this.isAdvisorScoped,
    required this.summary,
    required this.colors,
    required this.onOpenAllStudents,
    required this.onOpenIncompleteStudents,
    required this.onOpenAttentionStudents,
  });

  final bool isWide;
  final bool isAdvisorScoped;
  final DashboardSummary summary;
  final AdvisightColors colors;
  final VoidCallback onOpenAllStudents;
  final VoidCallback onOpenIncompleteStudents;
  final VoidCallback onOpenAttentionStudents;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final highVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.high,
      brightness: brightness,
    );
    final medVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.medium,
      brightness: brightness,
    );
    final lowVis = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.low,
      brightness: brightness,
    );
    final neutralVis = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: brightness,
      hasIncompleteData: true,
    );

    final cards = [
      SummaryStatCard(
        title: isAdvisorScoped
            ? 'Mahasiswa Cakupan PA'
            : 'Total Mahasiswa Terdata',
        value: summary.totalStudents,
        icon: Icons.groups_outlined,
        accentColor: colors.brandPrimary,
        badgeBackgroundColor: colors.surfaceSubtle,
        caption: isAdvisorScoped
            ? 'Terhubung ke akun PA Anda'
            : 'Seluruh responden terdata (Opsi B)',
        onTap: onOpenAllStudents,
      ),
      SummaryStatCard(
        title: 'Siap Analisis Lengkap',
        value: summary.readyForBothCount,
        icon: Icons.fact_check_outlined,
        accentColor: colors.brandSecondary,
        badgeBackgroundColor: colors.surfaceSubtle,
        caption: 'IPK, absensi, & asesmen terpenuhi',
        onTap: onOpenAllStudents,
      ),
      SummaryStatCard(
        title: 'Data Belum Lengkap',
        value: summary.incompleteDataCount,
        icon: neutralVis.icon,
        accentColor: neutralVis.foregroundColor,
        badgeBackgroundColor: neutralVis.softBackground,
        caption: 'Belum dapat diklasifikasikan aman',
        onTap: onOpenIncompleteStudents,
      ),
      SummaryStatCard(
        title: 'Prioritas Tinggi',
        value: summary.highPriorityCount,
        pendingLabel: 'Belum Dianalisis',
        icon: highVis.icon,
        accentColor: highVis.foregroundColor,
        badgeBackgroundColor: highVis.softBackground,
        caption: summary.hasComputedPriorities
            ? 'Dari ${summary.analyzedFuzzyCount} mahasiswa dianalisis'
            : 'Menunggu analisis prioritas',
        onTap: onOpenAttentionStudents,
      ),
      SummaryStatCard(
        title: 'Perlu Diperhatikan',
        value: summary.mediumPriorityCount,
        pendingLabel: 'Belum Dianalisis',
        icon: medVis.icon,
        accentColor: medVis.foregroundColor,
        badgeBackgroundColor: medVis.softBackground,
        caption: summary.hasComputedPriorities
            ? 'Dari ${summary.analyzedFuzzyCount} mahasiswa dianalisis'
            : 'Menunggu analisis prioritas',
        onTap: onOpenAttentionStudents,
      ),
      SummaryStatCard(
        title: 'Aman',
        value: summary.lowPriorityCount,
        pendingLabel: 'Belum Dianalisis',
        icon: lowVis.icon,
        accentColor: lowVis.foregroundColor,
        badgeBackgroundColor: lowVis.softBackground,
        caption: summary.hasComputedPriorities
            ? 'Dari ${summary.analyzedFuzzyCount} mahasiswa dianalisis'
            : 'Tidak mencakup data belum lengkap',
        onTap: onOpenAllStudents,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 3 : (isWide ? 3 : 2);
        const spacing = 12.0;
        final itemWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: itemWidth, child: card),
          ],
        );
      },
    );
  }
}

class _IncompleteBreakdownStrip extends StatelessWidget {
  const _IncompleteBreakdownStrip({
    required this.summary,
    required this.colors,
  });

  final DashboardSummary summary;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final neutral = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: Theme.of(context).brightness,
      hasIncompleteData: true,
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (summary.waitingAttendanceCount > 0)
          StatusBadge(
            label: 'Menunggu Absensi: ${summary.waitingAttendanceCount}',
            color: neutral.foregroundColor,
            backgroundColor: neutral.softBackground,
            borderColor: neutral.borderColor,
            icon: Icons.event_busy_outlined,
          ),
        if (summary.incompleteAssessmentCount > 0)
          StatusBadge(
            label:
                'Asesmen Belum Lengkap: ${summary.incompleteAssessmentCount}',
            color: neutral.foregroundColor,
            backgroundColor: neutral.softBackground,
            borderColor: neutral.borderColor,
            icon: Icons.assignment_late_outlined,
          ),
        if (summary.missingGpaCount > 0)
          StatusBadge(
            label: 'IPK Tidak Tersedia: ${summary.missingGpaCount}',
            color: neutral.foregroundColor,
            backgroundColor: neutral.softBackground,
            borderColor: neutral.borderColor,
            icon: Icons.school_outlined,
          ),
      ],
    );
  }
}

class _AttentionSection extends StatelessWidget {
  const _AttentionSection({
    required this.isWide,
    required this.summary,
    required this.onComputePriorities,
    required this.onOpenStudents,
    required this.onOpenStudentDetail,
  });

  final bool isWide;
  final DashboardSummary summary;
  final VoidCallback onComputePriorities;
  final VoidCallback onOpenStudents;
  final void Function(StudentAttentionPreview preview) onOpenStudentDetail;

  @override
  Widget build(BuildContext context) {
    switch (summary.priorityAvailability) {
      case DashboardPriorityAvailability.noStudents:
        return const Card(
          child: EmptyStateView(
            icon: Icons.groups_outlined,
            title: 'Belum Ada Mahasiswa Terdata',
            subtitle:
                'Belum ada mahasiswa yang dapat dievaluasi untuk pendampingan.',
          ),
        );

      case DashboardPriorityAvailability.incompleteDataOnly:
        return Card(
          child: EmptyStateView(
            icon: Icons.hourglass_empty_rounded,
            title: 'Belum Ada Data Siap Analisis',
            subtitle:
                'Mahasiswa terdata saat ini masih menunggu kelengkapan IPK, '
                'absensi, atau kuesioner Self Assessment.',
            actionLabel: 'Lihat Daftar Mahasiswa',
            onAction: onOpenStudents,
          ),
        );

      case DashboardPriorityAvailability.notAnalyzedYet:
        return Card(
          child: EmptyStateView(
            icon: Icons.analytics_outlined,
            title: 'Prioritas Mahasiswa Belum Dihitung',
            subtitle:
                'Klik "Hitung Prioritas" untuk memetakan mahasiswa '
                'yang memerlukan perhatian lebih dulu.',
            actionLabel: summary.isCalculatingPriorities
                ? null
                : 'Hitung Prioritas',
            onAction: summary.isCalculatingPriorities
                ? null
                : onComputePriorities,
          ),
        );

      case DashboardPriorityAvailability.partial:
      case DashboardPriorityAvailability.available:
        if (summary.attentionStudents.isEmpty) {
          return Card(
            child: EmptyStateView(
              icon: Icons.verified_outlined,
              title: 'Tidak Ada Mahasiswa Perlu Perhatian',
              subtitle:
                  'Dari ${summary.analyzedFuzzyCount} mahasiswa siap data yang '
                  'telah dianalisis, seluruhnya berada pada status Aman.',
              actionLabel: 'Lihat Daftar Mahasiswa',
              onAction: onOpenStudents,
            ),
          );
        }

        if (!isWide) {
          return Column(
            children: [
              for (var i = 0; i < summary.attentionStudents.length; i++) ...[
                StudentPreviewCard(
                  preview: summary.attentionStudents[i],
                  onTap: () =>
                      onOpenStudentDetail(summary.attentionStudents[i]),
                ),
                if (i < summary.attentionStudents.length - 1)
                  const SizedBox(height: 10),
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
                for (final item in summary.attentionStudents)
                  SizedBox(
                    width: cardWidth,
                    child: StudentPreviewCard(
                      preview: item,
                      onTap: () => onOpenStudentDetail(item),
                    ),
                  ),
              ],
            );
          },
        );
    }
  }
}
