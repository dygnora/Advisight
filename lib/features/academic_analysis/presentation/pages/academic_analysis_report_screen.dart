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
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../forward_chaining/presentation/providers/fc_providers.dart';
import '../../../students/data/policies/student_access_policy_impl.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/domain/policies/student_access_policy.dart';
import '../../../students/presentation/providers/student_providers.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/entities/pdf_export_result.dart';
import '../providers/academic_analysis_providers.dart';
import '../providers/pdf_export_provider.dart';
import '../widgets/advisor_decision_note_card.dart';
import '../widgets/forward_chaining_section_card.dart';
import '../widgets/fuzzy_result_section_card.dart';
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

  Future<void> _handleExportPdf(
    BuildContext context,
    WidgetRef ref,
    AcademicAnalysisReport report,
    KnowledgeBase knowledgeBase,
    AdvisorProfile actor,
    StudentAccessPolicy accessPolicy,
  ) async {
    final result = await ref
        .read(pdfExportControllerProvider.notifier)
        .exportReport(
          report,
          knowledgeBase: knowledgeBase,
          actor: actor,
          accessPolicy: accessPolicy,
          advisorName: actor.isAdvisor ? actor.fullName : null,
        );
    if (!context.mounted) return;

    final exportState = ref.read(pdfExportControllerProvider);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    if (result != null) {
      final message = result.outcome == PdfDeliveryOutcome.dismissed
          ? 'Menu berbagi PDF ditutup (${result.fileName}).'
          : 'Laporan PDF siap dibagikan (${result.fileName}).';
      messenger.showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    if (exportState.errorMessage != null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(exportState.errorMessage!),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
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

        if (advisor.isStudent && advisor.linkedRespondentId != studentId) {
          return Scaffold(
            appBar: AppBar(title: const Text('Laporan Analisis Akademik')),
            body: const ErrorStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Akses Laporan Analisis Dibatasi',
              message: 'Anda hanya dapat mengakses laporan analisis milik sendiri.',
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
                  isAdvisorScoped: !advisor.isAdmin,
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
        final pdfExportState = ref.watch(pdfExportControllerProvider);
        final currentReport = reportAsync.asData?.value;
        final canExportCurrentReport =
            currentReport != null &&
            currentReport.student.respondentId == studentId;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Laporan Analisis Akademik'),
            actions: [
              if (canExportCurrentReport)
                IconButton(
                  tooltip: 'Ekspor PDF',
                  onPressed: pdfExportState.isExporting
                      ? null
                      : () => _handleExportPdf(
                          context,
                          ref,
                          currentReport,
                          knowledgeBase,
                          advisor,
                          policy,
                        ),
                  icon: pdfExportState.isExporting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined),
                ),
              if (canExportCurrentReport)
                IconButton(
                  tooltip: 'Perbarui Analisis',
                  onPressed: () => _refreshAnalysis(ref),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          body: reportAsync.when(
            loading: () => const LoadingStateView(
              message: 'Menyiapkan laporan analisis akademik mahasiswa...',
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
                        isAdvisorScoped: !advisor.isAdmin,
                      ),
                      const SizedBox(height: 14),
                      ReportHeaderCard(
                        report: report,
                        onBackToDetail: () => Navigator.of(context).pop(),
                        onRefreshAnalysis: () => _refreshAnalysis(ref),
                        onExportPdf: () => _handleExportPdf(
                          context,
                          ref,
                          report,
                          knowledgeBase,
                          advisor,
                          policy,
                        ),
                        isExportingPdf: pdfExportState.isExporting,
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Ringkasan Analisis Akademik',
                        subtitle: 'Gambaran terpadu kondisi prioritas dan kebutuhan pendampingan mahasiswa',
                      ),
                      const SizedBox(height: 10),
                      IntegratedSummarySectionCard(
                        report: report,
                        isWide: isWide,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Kondisi & Prioritas Pendampingan',
                        subtitle: 'Tingkat kebutuhan pendampingan berdasarkan indikator akademik (skala 0–100)',
                      ),
                      const SizedBox(height: 10),
                      FuzzyResultSectionCard(
                        execution: report.fuzzyExecution,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
                      const SizedBox(height: 20),
                      const SectionHeader(
                        title: 'Indikasi Permasalahan & Rekomendasi Tindakan',
                        subtitle: 'Identifikasi indikasi akademik dan langkah tindak lanjut untuk Dosen PA',
                      ),
                      const SizedBox(height: 10),
                      ForwardChainingSectionCard(
                        execution: report.fcExecution,
                        summaryPerspective: report.summary.fcPerspective,
                        knowledgeBase: knowledgeBase,
                        onRetryAnalysis: () => _refreshAnalysis(ref),
                      ),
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
