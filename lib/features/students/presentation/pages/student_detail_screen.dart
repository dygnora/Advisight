import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../academic_analysis/presentation/pages/academic_analysis_report_screen.dart';
import '../../../academic_analysis/presentation/providers/academic_analysis_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../data/policies/student_access_policy_impl.dart';
import '../../domain/entities/data_completeness.dart';
import '../../domain/entities/student_academic_profile.dart';
import '../../domain/services/student_directory_filter_service.dart';
import '../providers/student_directory_providers.dart';
import '../providers/student_providers.dart';

/// PA-centric Student Detail view prioritizing contextual mentoring status,
/// immediate follow-up guidance, readable academic indicators, and direct
/// navigation to the unified analysis report without exposing algorithm internals.
class StudentDetailScreen extends ConsumerWidget {
  const StudentDetailScreen({
    super.key,
    required this.studentId,
    this.initialProfile,
  });

  final String studentId;
  final StudentAcademicProfile? initialProfile;

  String _safeErrorMessage(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Data detail mahasiswa belum dapat dimuat saat ini.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final profileAsync = ref.watch(studentProfileByIdProvider(studentId));
    final batchState = ref.watch(dashboardFuzzyBatchProvider);
    final filterService = ref.watch(studentDirectoryFilterServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Mahasiswa')),
      body: advisorAsync.when(
        loading: () =>
            const LoadingStateView(message: 'Memeriksa hak akses Dosen PA...'),
        error: (err, _) => ErrorStateView(
          title: err is AuthorizationFailure
              ? 'Akses Advisight Ditolak'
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
              message: 'Pastikan Anda masuk menggunakan akun Dosen PA yang terdaftar.',
            );
          }

          if (advisor.isStudent && advisor.linkedRespondentId != studentId) {
            return const ErrorStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Akses Data Mahasiswa Dibatasi',
              message: 'Anda hanya dapat melihat data akademik milik sendiri.',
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

          final resolvedProfile = profileAsync.when(
            data: (found) => found ?? initialProfile,
            loading: () => initialProfile,
            error: (_, _) => initialProfile,
          );

          if (resolvedProfile == null) {
            if (profileAsync.isLoading) {
              return const LoadingStateView(
                message: 'Memuat detail data mahasiswa...',
              );
            }
            if (profileAsync.hasError) {
              return ErrorStateView(
                title: 'Gagal Memuat Detail Mahasiswa',
                message: _safeErrorMessage(profileAsync.error!),
                onRetry: () => ref.invalidate(studentAcademicProfilesProvider),
              );
            }
            return const ErrorStateView(
              title: 'Data Mahasiswa Tidak Ditemukan',
              message: 'Mahasiswa yang dipilih tidak tersedia pada sumber data saat ini.',
            );
          }

          final prioritySnapshot = filterService.resolvePriority(
            resolvedProfile,
            batchState.outcomesByStudentId[resolvedProfile.respondentId],
          );

          return LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              final horizontalPadding = isWide
                  ? ((constraints.maxWidth - AppConstants.maxContentWidth)
                            .clamp(32.0, double.infinity)) /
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
                    isAdvisorScoped: !advisor.isAdmin,
                  ),
                  const SizedBox(height: 14),
                  _ContextualStudentHeroCard(
                    profile: resolvedProfile,
                    priority: prioritySnapshot,
                  ),
                  const SizedBox(height: 16),
                  _AnalysisBridgeCard(
                    profile: resolvedProfile,
                    priority: prioritySnapshot,
                    onOpenReport: () {
                      ref
                          .read(selectedStudentIdProvider.notifier)
                          .select(resolvedProfile.respondentId);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AcademicAnalysisReportScreen(
                            studentId: resolvedProfile.respondentId,
                            initialProfile: resolvedProfile,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const SectionHeader(
                    title: 'Indikator Akademik Utama',
                    subtitle: 'Data aktual dari AkademikQ (nilai kosong tidak diisi nol)',
                  ),
                  const SizedBox(height: 10),
                  _AcademicMetricsCard(profile: resolvedProfile),
                  const SizedBox(height: 20),
                  const SectionHeader(
                    title: 'Kelengkapan Data Analisis',
                    subtitle: 'Kesiapan indikator untuk menentukan prioritas dan indikasi permasalahan',
                  ),
                  const SizedBox(height: 10),
                  _IndependentReadinessSection(
                    isWide: isWide,
                    readiness: resolvedProfile.readiness,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ContextualStudentHeroCard extends StatelessWidget {
  const _ContextualStudentHeroCard({
    required this.profile,
    required this.priority,
  });

  final StudentAcademicProfile profile;
  final StudentPrioritySnapshot priority;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEvaluated = priority.status == StudentPriorityStatus.evaluated;
    final hasIncomplete =
        priority.status == StudentPriorityStatus.incompleteData;
    final isFailed = priority.status == StudentPriorityStatus.evaluationFailed;

    final visual = StudentStatusColorMapper.fromPriority(
      category: isEvaluated ? priority.priorityCategory : null,
      brightness: theme.brightness,
      hasIncompleteData: hasIncomplete,
      evaluationFailed: isFailed,
    );

    final metaParts = <String>[
      if (profile.studyProgramName.trim().isNotEmpty &&
          profile.studyProgramName != '-')
        profile.studyProgramName,
      if (profile.concentrationName.trim().isNotEmpty &&
          profile.concentrationName != '-')
        profile.concentrationName,
      'Angkatan ${profile.cohortYear}',
      profile.classType.dbValue,
    ];

    final String statusSummary;
    if (isEvaluated && priority.guidance != null) {
      statusSummary =
          '${priority.guidance!.headline} — ${priority.guidance!.urgencyFrame}.';
    } else if (isFailed) {
      statusSummary =
          priority.errorMessage ??
          'Analisis prioritas belum berhasil diproses pada sesi ini.';
    } else if (hasIncomplete) {
      statusSummary = 'Data akademik belum lengkap. Lengkapi indikator sebelum menentukan prioritas pendampingan.';
    } else {
      statusSummary = 'Data siap dianalisis. Buka halaman Analisis Lengkap untuk melihat indikasi dan rekomendasi PA.';
    }

    return Container(
      decoration: BoxDecoration(
        color: visual.softBackground,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: visual.borderColor),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PriorityBadge(
                category: isEvaluated ? priority.priorityCategory : null,
                score: isEvaluated ? priority.finalScore : null,
                hasIncompleteData: hasIncomplete,
                evaluationFailed: isFailed,
              ),
              if (isEvaluated && priority.finalScore != null)
                Text(
                  'Skor Prioritas: ${AppFormatters.formatScore(priority.finalScore)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: visual.foregroundColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: visual.accentColor.withValues(alpha: 0.22),
                child: Text(
                  profile.fullName.isNotEmpty
                      ? profile.fullName[0].toUpperCase()
                      : 'M',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    color: visual.foregroundColor,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.fullName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'NIM ${profile.nim}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaParts.join(' • '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardTheme.color ?? theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: visual.borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(visual.icon, size: 18, color: visual.foregroundColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusSummary,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisBridgeCard extends StatelessWidget {
  const _AnalysisBridgeCard({
    required this.profile,
    required this.priority,
    required this.onOpenReport,
  });

  final StudentAcademicProfile profile;
  final StudentPrioritySnapshot priority;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final readiness = profile.readiness;
    final guidance = priority.guidance;

    final String helperText;
    if (readiness.isBothReady) {
      helperText = 'Tinjau ringkasan kondisi akademik, indikasi permasalahan, dan rekomendasi tindak lanjut pendampingan secara lengkap.';
    } else if (readiness.isPartialReady) {
      final readyLabel = profile.isFuzzyReady
          ? 'analisis prioritas pendampingan'
          : 'analisis permasalahan akademik';
      final unreadyLabel = profile.isFuzzyReady
          ? 'analisis permasalahan akademik'
          : 'analisis prioritas pendampingan';
      helperText =
          'Saat ini baru $readyLabel yang siap ($unreadyLabel menunggu kelengkapan data) sehingga laporan akan tampil parsial.';
    } else {
      helperText = 'Data akademik belum memenuhi syarat untuk analisis. Lengkapi IPK, kehadiran, atau asesmen mahasiswa di AkademikQ terlebih dahulu.';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.assignment_outlined,
                  color: readiness.isAnyReady
                      ? colors.brandPrimary
                      : StudentStatusColorMapper.fromPriority(
                          category: null,
                          brightness: theme.brightness,
                          hasIncompleteData: true,
                        ).accentColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ringkasan Kondisi & Analisis Lengkap',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (guidance != null) ...[
              const SizedBox(height: 10),
              Text(guidance.interpretation, style: theme.textTheme.bodyMedium),
              if (guidance.followUpSuggestions.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Langkah Pendampingan Disarankan:',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final step in guidance.followUpSuggestions.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(
                          child: Text(step, style: theme.textTheme.bodySmall),
                        ),
                      ],
                    ),
                  ),
              ],
              const Divider(height: 20),
            ] else ...[
              const SizedBox(height: 8),
            ],
            Text(
              helperText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: readiness.isAnyReady ? onOpenReport : null,
                icon: const Icon(Icons.description_outlined),
                label: const Text('Lihat Analisis Mahasiswa'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AcademicMetricsCard extends StatelessWidget {
  const _AcademicMetricsCard({required this.profile});

  final StudentAcademicProfile profile;

  @override
  Widget build(BuildContext context) {
    final colors = context.advisightColors;

    final gpaAvailable =
        profile.gpa != null &&
        profile.gpa!.isFinite &&
        profile.gpa! >= AppConstants.minGpa &&
        profile.gpa! <= AppConstants.maxGpa;
    final attAvailable =
        profile.attendanceAverage != null &&
        profile.attendanceCompletionStatus == AttendanceStatus.complete &&
        profile.completedSemesters >= 4;
    final seValidRange =
        profile.selfEfficacyScore != null &&
        profile.selfEfficacyScore!.isFinite &&
        profile.selfEfficacyScore! >= AppConstants.minSelfEfficacy &&
        profile.selfEfficacyScore! <= AppConstants.maxSelfEfficacy;
    final seComplete =
        seValidRange &&
        (profile.assessmentStatus?.isSubmittedOrLocked ?? false) &&
        profile.totalActiveQuestionsCount > 0 &&
        profile.answeredQuestionsCount >= profile.totalActiveQuestionsCount;

    final seDisplayValue = profile.selfEfficacyScore == null
        ? 'Belum tersedia'
        : seValidRange
        ? '${AppFormatters.formatSelfEfficacy(profile.selfEfficacyScore)} / 4,00'
        : '${profile.selfEfficacyScore!.toStringAsFixed(2)} (Di luar skala 1–4)';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _MetricRow(
              icon: Icons.school_outlined,
              label: 'Indeks Prestasi Kumulatif (IPK)',
              value: AppFormatters.formatGpa(profile.gpa),
              subtitle: gpaAvailable
                  ? 'Skala 0,00 – 4,00'
                  : 'Data IPK belum tersedia atau belum valid',
              progress: gpaAvailable
                  ? (profile.gpa! / AppConstants.maxGpa).clamp(0.0, 1.0)
                  : null,
              isComplete: gpaAvailable,
              colors: colors,
            ),
            const Divider(height: 22),
            _MetricRow(
              icon: Icons.event_available_outlined,
              label: 'Rata-rata Kehadiran Akhir',
              value: AppFormatters.formatAttendance(profile.attendanceAverage),
              subtitle:
                  'Status: ${profile.attendanceCompletionStatus.label} (${profile.completedSemesters}/4 semester)',
              progress: attAvailable
                  ? (profile.attendanceAverage! / 100.0).clamp(0.0, 1.0)
                  : null,
              isComplete: attAvailable,
              colors: colors,
            ),
            const Divider(height: 22),
            _MetricRow(
              icon: Icons.psychology_alt_outlined,
              label: 'Keyakinan Diri Belajar (Skala 1–4)',
              value: seDisplayValue,
              subtitle:
                  'Kuesioner ${profile.assessmentStatus?.dbValue ?? 'BELUM DIISI'} • ${profile.answeredQuestionsCount}/${profile.totalActiveQuestionsCount} pertanyaan aktif terjawab',
              progress: seValidRange
                  ? ((profile.selfEfficacyScore! - 1.0) / 3.0).clamp(0.0, 1.0)
                  : null,
              isComplete: seComplete,
              colors: colors,
            ),
          ],
        ),
      ),
    );
  }
}

class _IndependentReadinessSection extends StatelessWidget {
  const _IndependentReadinessSection({
    required this.isWide,
    required this.readiness,
  });

  final bool isWide;
  final AcademicReadiness readiness;

  static String _paFriendlyTitle(String rawMethodName) {
    final lower = rawMethodName.toLowerCase();
    if (lower.contains('fuzzy')) return 'Analisis Prioritas Pendampingan';
    if (lower.contains('forward')) return 'Analisis Permasalahan Akademik';
    return rawMethodName;
  }

  static String _paFriendlySummary(MethodReadiness readiness) {
    final title = _paFriendlyTitle(readiness.methodName);
    if (readiness.isReady) {
      return 'Data memenuhi syarat untuk $title.';
    }
    return 'Data belum lengkap untuk $title.';
  }

  @override
  Widget build(BuildContext context) {
    final priorityCard = _ReadinessDetailCard(
      displayTitle: _paFriendlyTitle(readiness.fuzzyReadiness.methodName),
      summaryText: _paFriendlySummary(readiness.fuzzyReadiness),
      readiness: readiness.fuzzyReadiness,
    );
    final issueCard = _ReadinessDetailCard(
      displayTitle: _paFriendlyTitle(readiness.fcReadiness.methodName),
      summaryText: _paFriendlySummary(readiness.fcReadiness),
      readiness: readiness.fcReadiness,
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: priorityCard),
          const SizedBox(width: 12),
          Expanded(child: issueCard),
        ],
      );
    }

    return Column(
      children: [priorityCard, const SizedBox(height: 10), issueCard],
    );
  }
}

class _ReadinessDetailCard extends StatelessWidget {
  const _ReadinessDetailCard({
    required this.displayTitle,
    required this.summaryText,
    required this.readiness,
  });

  final String displayTitle;
  final String summaryText;
  final MethodReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final visual = StudentStatusColorMapper.fromPriority(
      category: null,
      brightness: theme.brightness,
      hasIncompleteData: !readiness.isReady,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  displayTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                StatusBadge(
                  label: readiness.isReady ? 'Siap' : 'Belum Siap',
                  color: readiness.isReady
                      ? colors.brandPrimary
                      : visual.foregroundColor,
                  backgroundColor: colors.surfaceSubtle,
                  borderColor: colors.cardBorder,
                  icon: readiness.isReady
                      ? Icons.check_circle_outline_rounded
                      : Icons.hourglass_bottom_rounded,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              summaryText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (readiness.issues.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final issue in readiness.issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.circle, size: 6, color: colors.brandSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(issue, style: theme.textTheme.bodySmall),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.progress,
    required this.isComplete,
    required this.colors,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final double? progress;
  final bool isComplete;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: colors.brandPrimary),
            ),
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
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isComplete
                  ? Icons.check_circle_outline_rounded
                  : Icons.schedule_rounded,
              size: 18,
              color: isComplete ? colors.brandPrimary : colors.mutedIcon,
            ),
          ],
        ),
        if (progress != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: colors.surfaceSubtle,
              color: colors.brandPrimary,
            ),
          ),
        ],
      ],
    );
  }
}
