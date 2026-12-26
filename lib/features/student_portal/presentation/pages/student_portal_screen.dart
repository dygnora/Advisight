import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/validators/app_validators.dart';
import '../../../../core/widgets/advisight_brand_mark.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/login_timeout_settings_card.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../academic_analysis/domain/entities/academic_analysis_report.dart';
import '../../../academic_analysis/presentation/providers/academic_analysis_providers.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/presentation/providers/student_providers.dart';

/// Dedicated two-tab portal strictly for Mahasiswa (`student` role).
///
/// Omits Student Directory, Admin Management, PA Assignments, Technical
/// Diagnostics, and internal Forward Chaining rule tables.
class StudentPortalShellScreen extends ConsumerStatefulWidget {
  const StudentPortalShellScreen({super.key, required this.profile});

  final AdvisorProfile profile;

  @override
  ConsumerState<StudentPortalShellScreen> createState() =>
      _StudentPortalShellScreenState();
}

class _StudentPortalShellScreenState
    extends ConsumerState<StudentPortalShellScreen> {
  int _tabIndex = 0;
  bool _reminderBannerDismissed = false;

  Future<void> _openChangePasswordDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _StudentChangePasswordDialog(
        loginNim: widget.profile.loginNim,
      ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kata sandi Anda telah diperbarui. Status keamanan akun telah diperbarui.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Sesi akun Mahasiswa Anda akan diakhiri pada perangkat ini.',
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
  Widget build(BuildContext context) {
    if (!widget.profile.isStudent || !widget.profile.isActiveLinkedStudent) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppConstants.appName)),
        body: ErrorStateView(
          icon: Icons.lock_outline_rounded,
          title: 'Akses Mahasiswa Belum Aktif',
          message:
              'Akun Anda belum terhubung dengan data responden yang valid atau sedang dinonaktifkan. Hubungi Admin.',
          retryLabel: 'Keluar',
          onRetry: () => ref.read(signOutAdvisorUseCaseProvider).call(),
        ),
      );
    }

    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final showFirstLoginBanner =
        widget.profile.initialPasswordChangeRecommended &&
        !_reminderBannerDismissed;
    final pages = <Widget>[
      _StudentSelfSummaryTab(
        accountProfile: widget.profile,
        showPasswordReminder: showFirstLoginBanner,
        onChangePasswordNow: () {
          setState(() => _tabIndex = 1);
          _openChangePasswordDialog();
        },
        onDismissReminderLater: () {
          setState(() => _reminderBannerDismissed = true);
        },
      ),
      _StudentSelfProfileTab(
        accountProfile: widget.profile,
        onOpenChangePassword: _openChangePasswordDialog,
        onSignOut: _confirmSignOut,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTabletOrDesktop = constraints.maxWidth >= 760;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const AdvisightBrandMark(
              compact: true,
              iconSize: 18,
              showTagline: false,
            ),
            actions: [
              IconButton(
                tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Keluar dari Akun',
                onPressed: _confirmSignOut,
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: isTabletOrDesktop
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _tabIndex,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (i) =>
                          setState(() => _tabIndex = i),
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.insights_outlined),
                          selectedIcon: Icon(Icons.insights_rounded),
                          label: Text('Ringkasan'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: Text('Profil'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: IndexedStack(index: _tabIndex, children: pages),
                    ),
                  ],
                )
              : IndexedStack(index: _tabIndex, children: pages),
          bottomNavigationBar: isTabletOrDesktop
              ? null
              : NavigationBar(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: (i) => setState(() => _tabIndex = i),
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.insights_outlined),
                      selectedIcon: Icon(Icons.insights_rounded),
                      label: 'Ringkasan',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: 'Profil',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _StudentSelfSummaryTab extends ConsumerWidget {
  const _StudentSelfSummaryTab({
    required this.accountProfile,
    required this.showPasswordReminder,
    required this.onChangePasswordNow,
    required this.onDismissReminderLater,
  });

  final AdvisorProfile accountProfile;
  final bool showPasswordReminder;
  final VoidCallback onChangePasswordNow;
  final VoidCallback onDismissReminderLater;

  String _safeError(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Data akademik pribadi belum dapat dimuat saat ini.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(studentAcademicProfilesProvider);
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return profilesAsync.when(
      loading: () =>
          const LoadingStateView(message: 'Memuat data akademik pribadi...'),
      error: (err, _) => ErrorStateView(
        title: 'Data Akademik Tidak Dapat Dimuat',
        message: _safeError(err),
        onRetry: () => ref.invalidate(studentAcademicProfilesProvider),
      ),
      data: (evaluation) {
        final ownStudent = evaluation.records
            .where((s) => s.respondentId == accountProfile.linkedRespondentId)
            .cast<StudentAcademicProfile?>()
            .firstWhere((_) => true, orElse: () => null);

        if (ownStudent == null) {
          return EmptyStateView(
            icon: Icons.person_off_outlined,
            title: 'Data Responden Tidak Ditemukan',
            subtitle:
                'Data akademik untuk akun Anda belum tersedia pada sumber penelitian.',
            actionLabel: 'Muat Ulang',
            onAction: () => ref.invalidate(studentAcademicProfilesProvider),
          );
        }

        final analysisAsync = ref.watch(
          academicAnalysisForProfileProvider(ownStudent),
        );

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(studentAcademicProfilesProvider);
            await ref
                .read(studentAcademicProfilesProvider.future)
                .then<void>((_) {}, onError: (_, _) {});
          },
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxContentWidth,
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppConstants.spacingMd),
                children: [
                  if (showPasswordReminder) ...[
                    _InitialPasswordReminderBanner(
                      onChangeNow: onChangePasswordNow,
                      onLater: onDismissReminderLater,
                    ),
                    const SizedBox(height: 14),
                  ],
                  _StudentIdentityHeroCard(student: ownStudent),
                  const SizedBox(height: 14),
                  _StudentMetricsGrid(student: ownStudent),
                  const SizedBox(height: 14),
                  _StudentReadinessCard(student: ownStudent),
                  const SizedBox(height: 14),
                  analysisAsync.when(
                    loading: () => const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: LoadingStateView(
                          message: 'Menyiapkan ringkasan hasil analisis...',
                        ),
                      ),
                    ),
                    error: (err, _) => ErrorStateView(
                      title: 'Ringkasan Analisis Belum Tersedia',
                      message: _safeError(err),
                    ),
                    data: (report) => _StudentAnalysisSummaryCards(
                      report: report,
                      colors: colors,
                      theme: theme,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StudentIdentityHeroCard extends StatelessWidget {
  const _StudentIdentityHeroCard({required this.student});

  final StudentAcademicProfile student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusBadge(
              label: AppConstants.studentRoleDisplay,
              color: colors.brandPrimary,
              backgroundColor: colors.surfaceSubtle,
              borderColor: colors.cardBorder,
            ),
            const SizedBox(height: 10),
            Text(
              student.fullName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'NIM ${student.nim} • ${student.studyProgramName}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${student.concentrationName} • Kelas ${student.classType.dbValue} • Angkatan ${student.cohortYear}',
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

class _StudentMetricsGrid extends StatelessWidget {
  const _StudentMetricsGrid({required this.student});

  final StudentAcademicProfile student;

  @override
  Widget build(BuildContext context) {
    final gpaText = student.gpa != null
        ? student.gpa!.toStringAsFixed(2)
        : 'Belum tersedia';
    final attText = student.attendanceAverage != null
        ? '${student.attendanceAverage!.toStringAsFixed(2)}%'
        : 'Belum tersedia';
    final seText = student.selfEfficacyScore != null
        ? '${student.selfEfficacyScore!.toStringAsFixed(2)} / 4.00'
        : 'Belum tersedia';

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _MetricTile(
          icon: Icons.school_outlined,
          label: 'IPK',
          value: gpaText,
        ),
        _MetricTile(
          icon: Icons.fact_check_outlined,
          label: 'Rata-Rata Absensi (${student.completedSemesters}/4 Smt)',
          value: attText,
        ),
        _MetricTile(
          icon: Icons.psychology_outlined,
          label: 'Keyakinan Diri',
          value: seText,
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    return SizedBox(
      width: 280,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: colors.brandPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentReadinessCard extends StatelessWidget {
  const _StudentReadinessCard({required this.student});

  final StudentAcademicProfile student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final readiness = student.readiness;
    final isComplete = readiness.isBothReady;
    final missingIssues = <String>{
      ...readiness.fuzzyReadiness.issues,
      ...readiness.fcReadiness.issues,
    }.toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isComplete
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  color: isComplete
                      ? colors.brandPrimary
                      : colors.brandSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Status Kelengkapan Data Akademik',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              readiness.overallLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (missingIssues.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Catatan kelengkapan: ${missingIssues.join("; ")}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StudentAnalysisSummaryCards extends StatelessWidget {
  const _StudentAnalysisSummaryCards({
    required this.report,
    required this.colors,
    required this.theme,
  });

  final AcademicAnalysisReport report;
  final AdvisightColors colors;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final fuzzy = report.fuzzyOutcome;
    final fc = report.fcOutcome;
    final fuzzyPerspective = report.summary.fuzzyPerspective;
    final fcPerspective = report.summary.fcPerspective;
    final priority = fuzzy?.result?.priorityCategory;
    final visual = StudentStatusColorMapper.fromPriority(
      category: priority,
      brightness: theme.brightness,
      hasIncompleteData: !report.readiness.isBothReady,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ringkasan Kondisi Akademik Anda',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                if (fuzzy != null && fuzzy.isSuccess && fuzzy.result != null) ...[
                  Row(
                    children: [
                      PriorityBadge(category: priority),
                      const SizedBox(width: 10),
                      if (fuzzy.result!.finalScore != null)
                        Text(
                          'Skor Prioritas: ${fuzzy.result!.finalScore!.toStringAsFixed(2)}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: visual.foregroundColor,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    fuzzyPerspective.headline,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fuzzyPerspective.explanation,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ] else ...[
                  Text(
                    fuzzy?.errorMessage ??
                        fuzzyPerspective.explanation,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  report.summary.overallConclusion,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Indikasi Permasalahan & Rekomendasi',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                if (fc != null && fc.isSuccess) ...[
                  if (fcPerspective.derivedIndications.isEmpty)
                    Text(
                      'Tidak ada indikasi permasalahan akademik khusus yang terdeteksi dari data saat ini.',
                      style: theme.textTheme.bodySmall,
                    )
                  else ...[
                    Text(
                      'Indikasi yang perlu diperhatikan:',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final indication in fcPerspective.derivedIndications)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• $indication',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                  if (fcPerspective.recommendations.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Rekomendasi Langkah Pendampingan:',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final rec in fcPerspective.recommendations)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '• ${rec.title}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              rec.whyAppears,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ] else ...[
                  Text(
                    fc?.errorMessage ?? fcPerspective.explanation,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.cardBorder),
                  ),
                  child: Text(
                    'Catatan: Informasi ini merupakan ringkasan pendukung pendampingan akademik, bukan diagnosis pasti. Konsultasikan rencana studi lebih lanjut bersama Dosen PA Anda.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StudentSelfProfileTab extends ConsumerWidget {
  const _StudentSelfProfileTab({
    required this.accountProfile,
    required this.onOpenChangePassword,
    required this.onSignOut,
  });

  final AdvisorProfile accountProfile;
  final VoidCallback onOpenChangePassword;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final brightness = theme.brightness;
    final needsChange = accountProfile.initialPasswordChangeRecommended;
    final statusColors = StudentStatusColorMapper.fromPriority(
      category: needsChange ? PriorityCategory.medium : PriorityCategory.low,
      brightness: brightness,
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(AppConstants.spacingMd),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accountProfile.fullName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (accountProfile.loginNim != null &&
                        accountProfile.loginNim!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'NIM Login: ${accountProfile.loginNim!}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: 10),
                    StatusBadge(
                      label: AppConstants.studentRoleDisplay,
                      color: colors.brandPrimary,
                      backgroundColor: colors.surfaceSubtle,
                      borderColor: colors.cardBorder,
                    ),
                  ],
                ),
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
                      'Keamanan Akun',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StatusBadge(
                      label: needsChange
                          ? 'Kata Sandi Awal (NIM) Belum Diubah'
                          : 'Kata Sandi Pribadi Sudah Aktif',
                      color: statusColors.foregroundColor,
                      backgroundColor: statusColors.softBackground,
                      borderColor: statusColors.borderColor,
                      icon: needsChange
                          ? Icons.warning_amber_rounded
                          : Icons.verified_user_outlined,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      needsChange
                          ? 'Peringatan keamanan: Kata sandi awal Anda masih sama dengan NIM. Segera ganti kata sandi Anda dengan kombinasi huruf dan angka minimal 8 karakter.'
                          : 'Anda dapat mengganti kata sandi kapan saja demi menjaga keamanan akses data akademik.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: onOpenChangePassword,
                      icon: const Icon(Icons.lock_reset_rounded, size: 18),
                      label: Text(
                        needsChange
                            ? 'Ganti Password Sekarang'
                            : 'Ubah Password',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const LoginTimeoutSettingsCard(),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile(
                secondary: Icon(
                  isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined,
                ),
                title: const Text('Mode Gelap (Dark Mode)'),
                value: isDark,
                onChanged: (_) => ref.read(themeModeProvider.notifier).toggle(),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onSignOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                side: BorderSide(
                  color: theme.colorScheme.error.withValues(alpha: 0.45),
                ),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Keluar dari Akun'),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                '${AppConstants.appName} v1.0.0 • Intelligent Academic Advising System',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InitialPasswordReminderBanner extends StatelessWidget {
  const _InitialPasswordReminderBanner({
    required this.onChangeNow,
    required this.onLater,
  });

  final VoidCallback onChangeNow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final warnColors = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.medium,
      brightness: theme.brightness,
    );
    return Card(
      color: warnColors.softBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: warnColors.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: warnColors.foregroundColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Segera Ganti Kata Sandi Awal Anda',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: warnColors.foregroundColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Akun Anda masih menggunakan kata sandi awal yang sama dengan NIM. Kredensial ini lemah dan mudah ditebak—disarankan segera mengganti kata sandi di Pengaturan Akun.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onChangeNow,
                  icon: const Icon(Icons.lock_reset_rounded, size: 18),
                  label: const Text('Ganti Password Sekarang'),
                ),
                TextButton(
                  onPressed: onLater,
                  child: const Text('Nanti Saja'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentChangePasswordDialog extends ConsumerStatefulWidget {
  const _StudentChangePasswordDialog({this.loginNim});

  final String? loginNim;

  @override
  ConsumerState<_StudentChangePasswordDialog> createState() =>
      _StudentChangePasswordDialogState();
}

class _StudentChangePasswordDialogState
    extends ConsumerState<_StudentChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await ref
        .read(studentPasswordControllerProvider.notifier)
        .changePassword(
          currentPassword: _currentCtrl.text,
          newPassword: _newCtrl.text,
        );
    if (ok && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pwdState = ref.watch(studentPasswordControllerProvider);
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Ubah Kata Sandi Mahasiswa'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Masukkan kata sandi saat ini (jika baru pertama login, gunakan NIM Anda), lalu tentukan kata sandi baru minimal 8 karakter (huruf dan angka) dan berbeda dari NIM.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              if (pwdState.errorMessage != null) ...[
                Text(
                  pwdState.errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _currentCtrl,
                obscureText: _obscureCurrent,
                validator: AppValidators.studentLoginPassword,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Saat Ini',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureCurrent = !_obscureCurrent),
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newCtrl,
                obscureText: _obscureNew,
                validator: (val) => AppValidators.newStudentPassword(
                  val,
                  nim: widget.loginNim,
                ),
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Baru',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscureNew,
                validator: (val) =>
                    AppValidators.confirmPassword(val, _newCtrl.text),
                decoration: const InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi Baru',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: pwdState.isSubmitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: pwdState.isSubmitting ? null : _submit,
          child: Text(
            pwdState.isSubmitting ? 'Menyimpan...' : 'Simpan Kata Sandi',
          ),
        ),
      ],
    );
  }
}
