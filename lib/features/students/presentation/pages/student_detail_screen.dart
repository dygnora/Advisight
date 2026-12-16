import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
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

/// Academic Advisor (Dosen PA) Student Detail view showing identity, actual
/// academic data, independent Fuzzy/FC readiness, cached Fuzzy priority status
/// (without auto-running inference), and the FASE 5C analysis bridge action.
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

          try {
            policy.ensureAuthorized(advisor);
          } on AuthorizationException catch (e) {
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
                    isAdvisorScoped: policy.isAdvisorScoped,
                  ),
                  const SizedBox(height: 14),
                  _IdentitySectionCard(profile: resolvedProfile),
                  const SizedBox(height: 18),
                  const SectionHeader(
                    title: 'Ringkasan Data Akademik',
                    subtitle: 'Data aktual dari AkademikQ (nilai kosong tidak diisi nol)',
                  ),
                  const SizedBox(height: 10),
                  _AcademicMetricsCard(profile: resolvedProfile),
                  const SizedBox(height: 18),
                  const SectionHeader(
                    title: 'Kesiapan Analisis (Independen)',
                    subtitle: 'Persyaratan input Fuzzy Tsukamoto dan Forward Chaining diperiksa terpisah',
                  ),
                  const SizedBox(height: 10),
                  _IndependentReadinessSection(
                    isWide: isWide,
                    readiness: resolvedProfile.readiness,
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader(
                    title: 'Status Prioritas & Sistem Pakar',
                    subtitle: 'Menampilkan hasil yang sudah tersedia tanpa memicu perhitungan otomatis',
                  ),
                  const SizedBox(height: 10),
                  _PriorityAndExpertStatusSection(
                    isWide: isWide,
                    profile: resolvedProfile,
                    priority: prioritySnapshot,
                  ),
                  const SizedBox(height: 20),
                  _AnalysisBridgeCard(
                    profile: resolvedProfile,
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
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _IdentitySectionCard extends StatelessWidget {
  const _IdentitySectionCard({required this.profile});

  final StudentAcademicProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: colors.brandPrimary.withValues(alpha: 0.12),
                  child: Text(
                    profile.fullName.isNotEmpty
                        ? profile.fullName[0].toUpperCase()
                        : 'M',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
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
                        profile.fullName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'NIM (Identitas Akademik): ${profile.nim}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusBadge(
                  label: profile.readiness.overallLabel,
                  color: profile.readiness.isBothReady
                      ? colors.priorityLow
                      : (profile.readiness.isPartialReady
                            ? colors.brandSecondary
                            : colors.incompleteWarning),
                  icon: profile.readiness.isBothReady
                      ? Icons.verified_outlined
                      : Icons.hourglass_bottom_rounded,
                ),
                StatusBadge(
                  label: 'Kode ${profile.respondentCode}',
                  color: colors.brandPrimary,
                ),
              ],
            ),
            const Divider(height: 24),
            _InfoRow(label: 'Program Studi', value: profile.studyProgramName),
            const SizedBox(height: 8),
            _InfoRow(label: 'Konsentrasi', value: profile.concentrationName),
            const SizedBox(height: 8),
            _InfoRow(label: 'Angkatan', value: '${profile.cohortYear}'),
            const SizedBox(height: 8),
            _InfoRow(label: 'Kelas', value: profile.classType.dbValue),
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
                  ? 'Rentang valid 0,00 – 4,00'
                  : 'Data IPK belum tersedia atau di luar rentang valid',
              isComplete: gpaAvailable,
              colors: colors,
            ),
            const Divider(height: 20),
            _MetricRow(
              icon: Icons.event_available_outlined,
              label: 'Rata-rata Kehadiran Akhir',
              value: AppFormatters.formatAttendance(profile.attendanceAverage),
              subtitle:
                  'Status: ${profile.attendanceCompletionStatus.label} (${profile.completedSemesters}/4 semester)',
              isComplete: attAvailable,
              colors: colors,
            ),
            const Divider(height: 20),
            _MetricRow(
              icon: Icons.psychology_alt_outlined,
              label: 'Academic Self-Efficacy (Skala 1–4)',
              value: seDisplayValue,
              subtitle:
                  'Asesmen ${profile.assessmentStatus?.dbValue ?? 'BELUM DIISI'} • ${profile.answeredQuestionsCount}/${profile.totalActiveQuestionsCount} pertanyaan aktif terjawab',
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

  @override
  Widget build(BuildContext context) {
    final fuzzyCard = _ReadinessDetailCard(readiness: readiness.fuzzyReadiness);
    final fcCard = _ReadinessDetailCard(readiness: readiness.fcReadiness);

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: fuzzyCard),
          const SizedBox(width: 12),
          Expanded(child: fcCard),
        ],
      );
    }

    return Column(children: [fuzzyCard, const SizedBox(height: 10), fcCard]);
  }
}

class _ReadinessDetailCard extends StatelessWidget {
  const _ReadinessDetailCard({required this.readiness});

  final MethodReadiness readiness;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final color = readiness.isReady
        ? colors.priorityLow
        : colors.incompleteWarning;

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
                  readiness.methodName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                StatusBadge(
                  label: readiness.isReady ? 'Siap' : 'Belum Siap',
                  color: color,
                  icon: readiness.isReady
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              readiness.summaryMessage,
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
                      Icon(Icons.circle, size: 6, color: color),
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

class _PriorityAndExpertStatusSection extends StatelessWidget {
  const _PriorityAndExpertStatusSection({
    required this.isWide,
    required this.profile,
    required this.priority,
  });

  final bool isWide;
  final StudentAcademicProfile profile;
  final StudentPrioritySnapshot priority;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    final fuzzyStatusCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status Prioritas (Fuzzy Tsukamoto)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (priority.status == StudentPriorityStatus.evaluated) ...[
              PriorityBadge(
                category: priority.priorityCategory,
                score: priority.finalScore,
              ),
              if (priority.guidance != null) ...[
                const SizedBox(height: 10),
                Text(
                  '${priority.guidance!.subBandLabel} • ${priority.guidance!.urgencyFrame}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  priority.guidance!.headline,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ] else if (priority.status ==
                StudentPriorityStatus.evaluationFailed) ...[
              StatusBadge(
                label: 'Evaluasi Gagal',
                color: colors.priorityHigh,
                icon: Icons.error_outline_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                priority.errorMessage ??
                    'Terjadi kendala saat mengevaluasi Fuzzy Tsukamoto.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ] else ...[
              StatusBadge(
                label: 'Belum Dianalisis',
                color: priority.status == StudentPriorityStatus.incompleteData
                    ? colors.incompleteWarning
                    : colors.brandPrimary,
                icon: Icons.pending_outlined,
              ),
              const SizedBox(height: 8),
              Text(
                priority.status == StudentPriorityStatus.incompleteData
                    ? 'Evaluasi Fuzzy Tsukamoto belum dapat dijalankan karena data akademik belum lengkap.'
                    : 'Data memenuhi syarat, namun evaluasi Fuzzy Tsukamoto belum dijalankan pada sesi ini.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    final fcReady = profile.readiness.fcReadiness.isReady;
    final fcStatusCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status Sistem Pakar (Forward Chaining)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            StatusBadge(
              label: fcReady
                  ? 'Siap Dianalisis (Aturan R01–R16)'
                  : 'Belum Siap Dianalisis',
              color: fcReady ? colors.brandSecondary : colors.incompleteWarning,
              icon: fcReady
                  ? Icons.rule_folder_outlined
                  : Icons.hourglass_bottom_rounded,
            ),
            const SizedBox(height: 8),
            Text(
              fcReady
                  ? 'Indikasi kondisi akademik dan rekomendasi tindakan PA akan dihasilkan melalui halaman Analisis Mahasiswa (FASE 5C).'
                  : 'Forward Chaining belum dapat dijalankan hingga seluruh indikator input memenuhi validator.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: fuzzyStatusCard),
          const SizedBox(width: 12),
          Expanded(child: fcStatusCard),
        ],
      );
    }

    return Column(
      children: [fuzzyStatusCard, const SizedBox(height: 10), fcStatusCard],
    );
  }
}

class _AnalysisBridgeCard extends StatelessWidget {
  const _AnalysisBridgeCard({
    required this.profile,
    required this.onOpenReport,
  });

  final StudentAcademicProfile profile;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final readiness = profile.readiness;

    final String helperText;
    if (readiness.isBothReady) {
      helperText = 'Kedua metode (Fuzzy Tsukamoto dan Forward Chaining) siap dijalankan untuk menyusun laporan analisis terpadu.';
    } else if (readiness.isPartialReady) {
      final readyMethod = profile.isFuzzyReady
          ? 'Fuzzy Tsukamoto'
          : 'Forward Chaining';
      final unreadyMethod = profile.isFuzzyReady
          ? 'Forward Chaining'
          : 'Fuzzy Tsukamoto';
      helperText =
          'Hanya $readyMethod yang siap saat ini ($unreadyMethod belum siap). Analisis tetap dapat dijalankan dan akan menghasilkan laporan parsial.';
    } else {
      helperText = 'Data akademik belum memenuhi syarat untuk Fuzzy Tsukamoto maupun Forward Chaining. Lengkapi IPK, absensi, atau Self Assessment terlebih dahulu.';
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
                  Icons.analytics_outlined,
                  color: readiness.isAnyReady
                      ? colors.brandPrimary
                      : colors.incompleteWarning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Analisis Akademik Mahasiswa',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
                icon: const Icon(Icons.insights_rounded),
                label: const Text('Lihat Analisis Mahasiswa'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value.trim().isEmpty ? '-' : value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.isComplete,
    required this.colors,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final bool isComplete;
  final AdvisightColors colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = isComplete
        ? colors.priorityLow
        : colors.incompleteWarning;

    return Row(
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
          isComplete ? Icons.check_circle_rounded : Icons.schedule_rounded,
          size: 18,
          color: statusColor,
        ),
      ],
    );
  }
}
