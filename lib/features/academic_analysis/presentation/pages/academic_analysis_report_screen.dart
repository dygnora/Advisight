import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/widgets/environment_mode_banner.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../forward_chaining/presentation/providers/fc_providers.dart';
import '../../../students/data/policies/student_access_policy_impl.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/presentation/providers/student_providers.dart';
import '../providers/academic_analysis_providers.dart';
import '../widgets/advisor_decision_note_card.dart';
import '../widgets/forward_chaining_section_card.dart';
import '../widgets/fuzzy_result_section_card.dart';
import '../widgets/inference_process_details_card.dart';
import '../widgets/integrated_summary_section_card.dart';
import '../widgets/report_header_card.dart';

/// Unified Academic Analysis Report view integrating independent Fuzzy
/// Tsukamoto and Forward Chaining outputs from [RunAcademicAnalysisUseCase]
/// via [academicAnalysisByStudentIdProvider].
class AcademicAnalysisReportScreen extends ConsumerWidget {
  const AcademicAnalysisReportScreen({
    super.key,
    required this.studentId,
    this.initialProfile,
  });

  final String studentId;
  final StudentAcademicProfile? initialProfile;

  String _safeErrorMessage(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Laporan analisis belum dapat dimuat saat ini. Silakan coba lagi.';
  }

  void _refreshAnalysis(WidgetRef ref) {
    ref.invalidate(academicAnalysisByStudentIdProvider(studentId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final policy = ref.watch(studentAccessPolicyProvider);
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final knowledgeBase = ref.watch(fcKnowledgeBaseProvider);

    return advisorAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Laporan Analisis Akademik')),
        body: const LoadingStateView(
          message: 'Memeriksa hak akses Dosen PA...',
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Laporan Analisis Akademik')),
        body: ErrorStateView(
          title: 'Gagal Memeriksa Profil Dosen PA',
          message: _safeErrorMessage(err),
          onRetry: () => ref.invalidate(currentAdvisorProvider),
        ),
      ),
      data: (advisor) {
        if (advisor == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Laporan Analisis Akademik')),
            body: const ErrorStateView(
              title: 'Profil Dosen PA Tidak Tersedia',
              message: 'Pastikan Anda masuk menggunakan akun Dosen PA yang terdaftar.',
            ),
          );
        }

        try {
          policy.ensureAuthorized(advisor);
        } on AuthorizationException catch (e) {
          return Scaffold(
            appBar: AppBar(title: const Text('Laporan Analisis Akademik')),
            body: ListView(
              padding: const EdgeInsets.all(AppConstants.spacingMd),
              children: [
                EnvironmentModeBanner(
                  environmentConfig: envConfig,
                  isAdvisorScoped: policy.isAdvisorScoped,
                ),
                const SizedBox(height: 16),
                ErrorStateView(
                  icon: Icons.lock_outline_rounded,
                  title: 'Akses Laporan Analisis Diblokir',
                  message: e.message,
                ),
              ],
            ),
          );
        }

        final reportAsync = ref.watch(
          academicAnalysisByStudentIdProvider(studentId),
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text('Laporan Analisis Akademik'),
            actions: [
              if (reportAsync.hasValue && reportAsync.value != null)
                IconButton(
                  tooltip: 'Perbarui Analisis',
                  onPressed: () => _refreshAnalysis(ref),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          body: reportAsync.when(
            loading: () => const LoadingStateView(
              message: 'Menjalankan analisis paralel Fuzzy Tsukamoto dan Forward Chaining...',
            ),
            error: (err, _) => ErrorStateView(
              title: 'Gagal Memuat Laporan Analisis',
              message: _safeErrorMessage(err),
              retryLabel: 'Coba Analisis Lagi',
              onRetry: () {
                ref.invalidate(studentAcademicProfilesProvider);
                _refreshAnalysis(ref);
              },
            ),
            data: (report) {
              if (report == null || report.student.respondentId != studentId) {
                return ErrorStateView(
                  title: 'Laporan Mahasiswa Tidak Tersedia',
                  message: 'Data mahasiswa yang dipilih tidak ditemukan pada sumber data saat ini.',
                  retryLabel: 'Coba Analisis Lagi',
                  onRetry: () {
                    ref.invalidate(studentAcademicProfilesProvider);
                    _refreshAnalysis(ref);
                  },
                );
              }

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
                      ReportHeaderCard(
                        report: report,
                        onBackToDetail: () => Navigator.of(context).pop(),
                        onRefreshAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Ringkasan Hasil Analisis',
                        subtitle: 'Dua metode dijalankan paralel dan disatukan di lapisan laporan',
                      ),
                      const SizedBox(height: 10),
                      IntegratedSummarySectionCard(
                        report: report,
                        isWide: isWide,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Hasil Fuzzy Tsukamoto',
                        subtitle:
                            'Prioritas pendampingan akademik (skala 0–100)',
                      ),
                      const SizedBox(height: 10),
                      FuzzyResultSectionCard(
                        execution: report.fuzzyExecution,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Indikasi Permasalahan Akademik',
                        subtitle: 'Hasil inferensi Forward Chaining & rekomendasi tindakan PA',
                      ),
                      const SizedBox(height: 10),
                      ForwardChainingSectionCard(
                        execution: report.fcExecution,
                        summaryPerspective: report.summary.fcPerspective,
                        knowledgeBase: knowledgeBase,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      InferenceProcessDetailsCard(report: report),
                      const SizedBox(height: 20),
                      AdvisorDecisionNoteCard(
                        advisorDecisionNote: report.summary.advisorDecisionNote,
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
