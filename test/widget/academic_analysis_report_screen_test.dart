import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/app_exception.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/academic_analysis/domain/entities/academic_analysis_report.dart';
import 'package:advisight/features/academic_analysis/domain/entities/pdf_export_result.dart';
import 'package:advisight/features/academic_analysis/domain/repositories/academic_report_pdf_exporter.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/academic_analysis_report_screen.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/academic_analysis_providers.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/pdf_export_provider.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import 'package:advisight/features/forward_chaining/presentation/providers/fc_providers.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:advisight/features/students/presentation/pages/student_detail_screen.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:advisight/features/students/presentation/widgets/student_directory_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._advisor);

  final AdvisorProfile _advisor;

  @override
  bool get isAuthenticated => true;

  @override
  String? get currentUserId => _advisor.id;

  @override
  Stream<bool> watchAuthenticatedState() => Stream.value(true);

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _advisor;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => _advisor;

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => _advisor;

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {}

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) => throw UnimplementedError();

  @override
  Future<void> resendVerificationEmail({required String email}) async {}

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) async {}

  @override
  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  }) => throw UnimplementedError();
}

class _ThrowingFuzzyUseCase extends EvaluateFuzzyTsukamotoUseCase {
  @override
  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    throw StateError('Simulasi kegagalan Fuzzy');
  }
}

class _CountingOrchestrator extends RunAcademicAnalysisUseCase {
  _CountingOrchestrator();

  int calls = 0;

  @override
  Future<AcademicAnalysisReport> call(
    StudentAcademicProfile profile, {
    DateTime? analyzedAt,
    KnowledgeBase? overrideKnowledgeBase,
  }) {
    calls++;
    return super.call(
      profile,
      analyzedAt: analyzedAt,
      overrideKnowledgeBase: overrideKnowledgeBase,
    );
  }
}

class _FakePdfExporter implements AcademicReportPdfExporter {
  _FakePdfExporter(this._onExport);

  final Future<PdfExportResult> Function(AcademicAnalysisReport report)
  _onExport;

  int calls = 0;
  AcademicAnalysisReport? lastReport;

  @override
  Future<PdfExportResult> exportReport(
    AcademicAnalysisReport report, {
    KnowledgeBase? knowledgeBase,
    DateTime? generatedAt,
    String? advisorName,
  }) {
    calls++;
    lastReport = report;
    return _onExport(report);
  }
}

void main() {
  const validator = ValidateAcademicReadinessUseCase();

  final sampleAdvisor = AdvisorProfile(
    id: 'pa-1',
    fullName: 'Dr. Anisa Rahmawati',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'anisa@kampus.ac.id',
  );

  StudentAcademicProfile buildStudent({
    required String id,
    required String name,
    required String nim,
    double? gpa = 3.20,
    double? attendance = 85.0,
    AttendanceStatus attStatus = AttendanceStatus.complete,
    int completedSemesters = 4,
    double? selfEfficacy = 3.00,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int answered = 16,
    int totalActive = 16,
    AcademicReadiness? overrideReadiness,
  }) {
    final readiness =
        overrideReadiness ??
        validator(
          AcademicMetricsInput(
            gpa: gpa,
            assessmentStatus: assessmentStatus,
            completedSemesters: completedSemesters,
            attendanceAverage: attendance,
            attendanceCompletionStatus: attStatus,
            selfEfficacyScore: selfEfficacy,
            answeredQuestionsCount: answered,
            totalActiveQuestionsCount: totalActive,
          ),
        );

    return StudentAcademicProfile(
      respondentId: id,
      respondentCode: 'RESP-$id',
      fullName: name,
      nim: nim,
      classType: ClassType.reguler,
      cohortYear: 2022,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'c-1',
      concentrationName: 'Sistem Cerdas',
      gpa: gpa,
      assessmentStatus: assessmentStatus,
      completedSemesters: completedSemesters,
      attendanceAverage: attendance,
      attendanceCompletionStatus: attStatus,
      selfEfficacyScore: selfEfficacy,
      answeredQuestionsCount: answered,
      totalActiveQuestionsCount: totalActive,
      readiness: readiness,
    );
  }

  Future<void> scrollInReport(WidgetTester tester, Finder finder) async {
    final container = find.byType(AcademicAnalysisReportScreen);
    final scrollable = find.descendant(
      of: container,
      matching: find.byType(Scrollable),
    );
    final height = tester.getSize(container).height;
    for (var i = 0; i < 16; i++) {
      if (finder.evaluate().isEmpty) {
        await tester.drag(scrollable, const Offset(0, -320));
        await tester.pumpAndSettle();
        continue;
      }
      final dy = tester.getCenter(finder.first).dy;
      if (dy >= 90 && dy <= height - 90) return;
      final deltaY = dy > height - 90 ? -320.0 : 320.0;
      await tester.drag(scrollable, Offset(0, deltaY));
      await tester.pumpAndSettle();
    }
  }

  Future<void> pumpReportScreen(
    WidgetTester tester, {
    required String studentId,
    required List<StudentAcademicProfile> students,
    Size size = const Size(390, 844),
    ThemeData? theme,
    RunAcademicAnalysisUseCase? orchestrator,
    KnowledgeBase? knowledgeBase,
    AcademicReportPdfExporter? pdfExporter,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(
            _FakeAuthRepo(sampleAdvisor),
          ),
          appEnvironmentConfigProvider.overrideWithValue(
            const AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
          studentAcademicProfilesProvider.overrideWith(
            (_) => StudentAccessEvaluation(
              records: students,
              accessMode: StudentAccessMode.adminFull,
              isAdvisorScoped: false,
              noticeMessage: 'Mode development',
            ),
          ),
          if (orchestrator != null)
            runAcademicAnalysisUseCaseProvider.overrideWithValue(orchestrator),
          if (knowledgeBase != null)
            fcKnowledgeBaseProvider.overrideWithValue(knowledgeBase),
          if (pdfExporter != null)
            academicReportPdfExporterProvider.overrideWithValue(pdfExporter),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          home: AcademicAnalysisReportScreen(studentId: studentId),
        ),
      ),
    );
  }

  group('AcademicAnalysisReportScreen (FASE 5C)', () {
    testWidgets(
      'renders full integrated report, Fuzzy metrics, FC indications/recommendations, collapsible R10/R11/R14 trace, and dark mode on 390x844',
      (tester) async {
        final student = buildStudent(
          id: 's1',
          name: 'Budi Santoso',
          nim: '220001',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        );
        final countingOrchestrator = _CountingOrchestrator();

        await pumpReportScreen(
          tester,
          studentId: 's1',
          students: [student],
          size: const Size(390, 844),
          theme: AppTheme.darkTheme,
          orchestrator: countingOrchestrator,
        );
        await tester.pumpAndSettle();

        expect(countingOrchestrator.calls, 1);

        // Bagian 1 — Header
        expect(find.text('Laporan Analisis Akademik'), findsAtLeastNWidgets(1));
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Status Analisis: Lengkap'), findsOneWidget);
        expect(find.text('Kembali ke Detail Mahasiswa'), findsOneWidget);

        // Bagian 2 — Ringkasan Hasil
        await scrollInReport(tester, find.text('Kesimpulan Terpadu'));
        expect(find.text('Skor Prioritas: 75.00 / 100'), findsOneWidget);
        expect(find.text('5 Rule Aktif'), findsNothing);
        expect(find.text('2 Indikasi Kondisi'), findsOneWidget);
        expect(find.text('4 Rekomendasi Tindakan'), findsOneWidget);
        expect(find.text('Kesimpulan Terpadu'), findsOneWidget);

        // Bagian 3 — Prioritas Pendampingan (tanpa rumus teknis Z*)
        await scrollInReport(
          tester,
          find.text('Skor Prioritas Pendampingan: 75.00 / 100'),
        );
        expect(
          find.text('Skor Prioritas Pendampingan: 75.00 / 100'),
          findsOneWidget,
        );
        expect(find.textContaining('Z*:'), findsNothing);

        // Bagian 4 — Indikasi Permasalahan & Rekomendasi (tanpa kode rule)
        await scrollInReport(
          tester,
          find.text('Indikasi Evaluasi Akademik Prioritas'),
        );
        expect(
          find.text('Indikasi Evaluasi Akademik Prioritas'),
          findsOneWidget,
        );
        expect(find.text('Aturan R01'), findsNothing);

        await scrollInReport(
          tester,
          find.text('Konsultasi Akademik Terpadu Prioritas'),
        );
        expect(
          find.text('Konsultasi Akademik Terpadu Prioritas'),
          findsAtLeastNWidgets(1),
        );

        // Detail Proses Sistem dipindahkan ke Diagnostik Teknis Internal
        expect(find.text('Detail Proses Sistem'), findsNothing);

        // Bagian 6 — Catatan PA
        await scrollInReport(
          tester,
          find.text('Catatan Keputusan untuk Dosen PA'),
        );
        expect(find.text('Catatan Keputusan untuk Dosen PA'), findsOneWidget);

        // Perbarui Analisis triggers orchestrator cleanly
        await tester.tap(find.byTooltip('Perbarui Analisis'));
        await tester.pumpAndSettle();
        expect(countingOrchestrator.calls, 2);
      },
    );

    testWidgets(
      'handles partial readiness (Fuzzy ready, FC notReady) without fake indications on 1100x800',
      (tester) async {
        final partialFuzzyOnly = buildStudent(
          id: 'pf1',
          name: 'Hadi Kusuma',
          nim: '220077',
          gpa: 3.10,
          attendance: 84.0,
          selfEfficacy: 2.85,
          overrideReadiness: const AcademicReadiness(
            fuzzyReadiness: MethodReadiness(
              methodName: 'Fuzzy Tsukamoto',
              isReady: true,
              issues: [],
              completenessStatus: DataCompletenessStatus.complete,
              summaryMessage: 'Data siap.',
            ),
            fcReadiness: MethodReadiness(
              methodName: 'Forward Chaining',
              isReady: false,
              issues: ['Prasyarat Forward Chaining belum lengkap.'],
              completenessStatus: DataCompletenessStatus.incompleteMultiple,
              summaryMessage: 'Forward Chaining belum siap dijalankan.',
            ),
            overallStatus: DataCompletenessStatus.incompleteMultiple,
          ),
        );

        await pumpReportScreen(
          tester,
          studentId: 'pf1',
          students: [partialFuzzyOnly],
          size: const Size(1100, 800),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Analisis: Parsial'), findsOneWidget);
        await scrollInReport(
          tester,
          find.text('Analisis Permasalahan Akademik Belum Dapat Dijalankan'),
        );
        expect(
          find.text('Analisis Permasalahan Akademik Belum Dapat Dijalankan'),
          findsOneWidget,
        );
        expect(
          find.text('Prasyarat Forward Chaining belum lengkap.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'handles partial failure (Fuzzy failed, FC succeeds) without fake priority and shows retry',
      (tester) async {
        final student = buildStudent(
          id: 'fc-only',
          name: 'Dewi Permata',
          nim: '220002',
          gpa: 3.85,
          attendance: 96.0,
          selfEfficacy: 3.80,
        );

        await pumpReportScreen(
          tester,
          studentId: 'fc-only',
          students: [student],
          orchestrator: RunAcademicAnalysisUseCase(
            evaluateFuzzyUseCase: _ThrowingFuzzyUseCase(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Analisis: Parsial'), findsOneWidget);
        await scrollInReport(
          tester,
          find.text('Analisis Prioritas Gagal Diproses'),
        );
        expect(find.text('Analisis Prioritas Gagal Diproses'), findsOneWidget);
        expect(find.text('Coba Analisis Lagi'), findsAtLeastNWidgets(1));

        await scrollInReport(
          tester,
          find.text('Pemeliharaan Capaian & Pengayaan Akademik'),
        );
        expect(
          find.text('Pemeliharaan Capaian & Pengayaan Akademik'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'handles both methods unavailable without null-to-zero coercion',
      (tester) async {
        final unready = buildStudent(
          id: 'u1',
          name: 'Indra Lesmana',
          nim: '220088',
          gpa: null,
          attendance: null,
          attStatus: AttendanceStatus.notStarted,
          completedSemesters: 0,
          selfEfficacy: null,
          answered: 0,
        );

        await pumpReportScreen(tester, studentId: 'u1', students: [unready]);
        await tester.pumpAndSettle();

        expect(find.text('Status Analisis: Tidak Tersedia'), findsOneWidget);
        await scrollInReport(
          tester,
          find.textContaining('Periksa dan lengkapi data IPK'),
        );
        expect(
          find.textContaining('Periksa dan lengkapi data IPK'),
          findsOneWidget,
        );
        await scrollInReport(
          tester,
          find.text('Prioritas Pendampingan Belum Dapat Ditentukan'),
        );
        expect(
          find.text('Prioritas Pendampingan Belum Dapat Ditentukan'),
          findsOneWidget,
        );
        await scrollInReport(
          tester,
          find.text('Analisis Permasalahan Akademik Belum Dapat Dijalankan'),
        );
        expect(
          find.text('Analisis Permasalahan Akademik Belum Dapat Dijalankan'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'treats FC noResult as valid non-failure while preserving Fuzzy result',
      (tester) async {
        final student = buildStudent(
          id: 'nr1',
          name: 'Citra Lestari',
          nim: '220009',
          gpa: 3.20,
          attendance: 85.0,
          selfEfficacy: 3.00,
        );
        const emptyKb = KnowledgeBase(
          version: 'empty-v1',
          isSimulationMode: true,
          validationNote: 'test',
          facts: [],
          rules: [],
          recommendations: [],
        );

        await pumpReportScreen(
          tester,
          studentId: 'nr1',
          students: [student],
          orchestrator: RunAcademicAnalysisUseCase(
            evaluateFcUseCase: EvaluateForwardChainingUseCase(
              knowledgeBase: emptyKb,
            ),
          ),
          knowledgeBase: emptyKb,
        );
        await tester.pumpAndSettle();

        expect(find.text('Status Analisis: Parsial'), findsOneWidget);
        await scrollInReport(
          tester,
          find.text('Tidak Ada Indikasi Terdeteksi'),
        );
        expect(find.text('Tidak Ada Indikasi Terdeteksi'), findsOneWidget);
        expect(
          find.text('Belum Ada Indikasi Permasalahan Spesifik yang Terdeteksi'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'konfirmasi langsung oleh Dosen PA tetap disarankan',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'displays loading and error states directly on AcademicAnalysisReportScreen and recovers via Coba Analisis Lagi',
      (tester) async {
        final completer =
            Completer<StudentAccessEvaluation<StudentAcademicProfile>>();
        var attempts = 0;
        final student = buildStudent(
          id: 'r-err',
          name: 'Budi Santoso',
          nim: '220001',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(sampleAdvisor),
              ),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              studentAcademicProfilesProvider.overrideWith((_) {
                attempts++;
                if (attempts == 1) return completer.future;
                return StudentAccessEvaluation(
                  records: [student],
                  accessMode: StudentAccessMode.adminFull,
                  isAdvisorScoped: false,
                  noticeMessage: 'Mode development',
                );
              }),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AcademicAnalysisReportScreen(studentId: 'r-err'),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.textContaining('Menyiapkan laporan analisis akademik mahasiswa'),
          findsOneWidget,
        );

        completer.completeError(
          const ServerFailure(
            'Gagal mengambil profil akademik untuk analisis.',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gagal Memuat Laporan Analisis'), findsOneWidget);
        expect(
          find.text('Gagal mengambil profil akademik untuk analisis.'),
          findsOneWidget,
        );
        expect(find.text('Coba Analisis Lagi'), findsOneWidget);

        await tester.tap(find.text('Coba Analisis Lagi'));
        await tester.pumpAndSettle();

        expect(attempts, 2);
        expect(find.text('Status Analisis: Lengkap'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
      },
    );

    testWidgets(
      'handles loading, error retry, and full navigation from Dashboard -> StudentList -> StudentDetail -> Report -> switch student',
      (tester) async {
        final completer =
            Completer<StudentAccessEvaluation<StudentAcademicProfile>>();
        var attempts = 0;

        final students = [
          buildStudent(
            id: 's1',
            name: 'Budi Santoso',
            nim: '220001',
            gpa: 2.30,
            attendance: 65.0,
            selfEfficacy: 2.10,
          ),
          buildStudent(
            id: 's2',
            name: 'Dewi Permata',
            nim: '220002',
            gpa: 3.85,
            attendance: 96.0,
            selfEfficacy: 3.80,
          ),
        ];

        tester.view.physicalSize = const Size(1100, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(sampleAdvisor),
              ),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              studentAcademicProfilesProvider.overrideWith((_) {
                attempts++;
                if (attempts == 1) return completer.future;
                return StudentAccessEvaluation(
                  records: students,
                  accessMode: StudentAccessMode.adminFull,
                  isAdvisorScoped: false,
                  noticeMessage: 'Mode development',
                );
              }),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const MainShellScreen(),
            ),
          ),
        );
        await tester.pump();

        // Navigate Dashboard -> Mahasiswa while loading
        await tester.tap(find.text('Mahasiswa'));
        await tester.pump();
        completer.completeError(const NetworkFailure('Koneksi terputus.'));
        await tester.pumpAndSettle();

        expect(find.text('Gagal Memuat Daftar Mahasiswa'), findsOneWidget);
        await tester.tap(find.text('Coba Lagi').last);
        await tester.pumpAndSettle();

        // Open Student 1 Detail -> Report
        await tester.tap(find.byType(StudentDirectoryCard).first);
        await tester.pumpAndSettle();
        await tester.drag(
          find.descendant(
            of: find.byType(StudentDetailScreen),
            matching: find.byType(Scrollable),
          ),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat Analisis Mahasiswa'));
        await tester.pumpAndSettle();

        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Skor Prioritas: 75.00 / 100'), findsOneWidget);

        // Return to Detail -> Back to List -> Open Student 2 Detail -> Report
        await tester.tap(find.text('Kembali ke Detail Mahasiswa'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Dewi Permata'));
        await tester.pumpAndSettle();
        await tester.drag(
          find.descendant(
            of: find.byType(StudentDetailScreen),
            matching: find.byType(Scrollable),
          ),
          const Offset(0, -600),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat Analisis Mahasiswa'));
        await tester.pumpAndSettle();

        // Must show Dewi Permata's low-priority report, NEVER Budi Santoso's cached report
        expect(find.text('Dewi Permata'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsNothing);
        expect(find.text('Skor Prioritas: 0.00 / 100'), findsOneWidget);
      },
    );
  });

  group('PDF Export Integration on AcademicAnalysisReportScreen (FASE 6A)', () {
    testWidgets(
      'displays Ekspor PDF action, prevents duplicate taps during loading, and does not recompute orchestrator',
      (tester) async {
        final student = buildStudent(
          id: 's1',
          name: 'Budi Santoso',
          nim: '220001',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        );
        final countingOrchestrator = _CountingOrchestrator();
        final exportCompleter = Completer<PdfExportResult>();
        final fakeExporter = _FakePdfExporter((_) => exportCompleter.future);

        await pumpReportScreen(
          tester,
          studentId: 's1',
          students: [student],
          orchestrator: countingOrchestrator,
          pdfExporter: fakeExporter,
        );
        await tester.pumpAndSettle();

        expect(countingOrchestrator.calls, 1);
        expect(find.text('Ekspor PDF'), findsOneWidget);
        expect(find.byTooltip('Ekspor PDF'), findsOneWidget);

        // Tap Ekspor PDF -> enters loading state
        await tester.tap(find.text('Ekspor PDF'));
        await tester.pump();

        expect(find.text('Membuat PDF...'), findsOneWidget);
        expect(fakeExporter.calls, 1);

        // Repeated taps on header button & AppBar icon must be ignored while in progress
        await tester.tap(find.text('Membuat PDF...'));
        await tester.tap(find.byTooltip('Ekspor PDF'));
        await tester.pump();
        expect(fakeExporter.calls, 1);

        // Complete export -> shows non-misleading share-sheet feedback
        exportCompleter.complete(
          PdfExportResult(
            fileName: 'Laporan_Analisis_Akademik_220001_20261214_1600.pdf',
            byteLength: 4096,
            channel: PdfDeliveryChannel.shareSheet,
            outcome: PdfDeliveryOutcome.shared,
            generatedAt: DateTime(2026, 12, 14, 16, 0),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ekspor PDF'), findsOneWidget);
        expect(
          find.textContaining('Laporan PDF siap dibagikan'),
          findsOneWidget,
        );
        expect(countingOrchestrator.calls, 1);
        expect(fakeExporter.lastReport?.student.nim, '220001');
      },
    );

    testWidgets(
      'handles PDF export error gracefully while keeping report visible and retryable',
      (tester) async {
        final student = buildStudent(
          id: 's1',
          name: 'Budi Santoso',
          nim: '220001',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        );
        var attempt = 0;
        final fakeExporter = _FakePdfExporter((_) async {
          attempt++;
          if (attempt == 1) {
            throw const ServerException(
              'Gagal membuka menu ekspor PDF perangkat. Silakan coba kembali.',
            );
          }
          return PdfExportResult(
            fileName: 'Laporan_Analisis_Akademik_220001_20261214_1605.pdf',
            byteLength: 2048,
            channel: PdfDeliveryChannel.shareSheet,
            outcome: PdfDeliveryOutcome.shared,
            generatedAt: DateTime(2026, 12, 14, 16, 5),
          );
        });

        await pumpReportScreen(
          tester,
          studentId: 's1',
          students: [student],
          pdfExporter: fakeExporter,
        );
        await tester.pumpAndSettle();

        // First export fails
        await tester.tap(find.text('Ekspor PDF'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Gagal membuka menu ekspor PDF perangkat. Silakan coba kembali.',
          ),
          findsOneWidget,
        );
        // Report content remains intact and usable
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Ekspor PDF'), findsOneWidget);

        // Second attempt succeeds cleanly
        await tester.tap(find.text('Ekspor PDF'));
        await tester.pumpAndSettle();

        expect(attempt, 2);
        expect(
          find.textContaining('Laporan PDF siap dibagikan'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'supports responsive 1100x800 layout in Dark Mode, AppBar PDF export trigger, and student-isolated export (FASE 6C)',
      (tester) async {
        final s1 = buildStudent(
          id: 's1',
          name: 'Budi Santoso',
          nim: '220001',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        );
        final s2 = buildStudent(
          id: 's2',
          name: 'Dewi Permata',
          nim: '220002',
          gpa: 3.85,
          attendance: 96.0,
          selfEfficacy: 3.80,
        );

        final fakeExporter = _FakePdfExporter(
          (report) async => PdfExportResult(
            fileName: 'Laporan_${report.student.nim}.pdf',
            byteLength: 1024,
            channel: PdfDeliveryChannel.shareSheet,
            outcome: PdfDeliveryOutcome.shared,
            generatedAt: DateTime(2026, 12, 14, 23, 50),
          ),
        );

        await pumpReportScreen(
          tester,
          studentId: 's2',
          students: [s1, s2],
          size: const Size(1100, 800),
          theme: AppTheme.darkTheme,
          pdfExporter: fakeExporter,
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Dewi Permata'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsNothing);

        // Trigger export from AppBar action button
        await tester.tap(find.byTooltip('Ekspor PDF'));
        await tester.pumpAndSettle();

        expect(fakeExporter.calls, 1);
        expect(fakeExporter.lastReport?.student.respondentId, 's2');
        expect(fakeExporter.lastReport?.student.nim, '220002');
        expect(fakeExporter.lastReport?.student.fullName, 'Dewi Permata');
        expect(
          find.textContaining('Laporan PDF siap dibagikan'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'hides Ekspor PDF action completely when PA access is blocked by fail-closed policy (FASE 6C)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final pendingAdvisor = sampleAdvisor.copyWith(
          role: AppUserRole.advisor,
          approvalStatus: AdvisorApprovalStatus.pending,
        );

        await tester.pumpWidget(
          ProviderScope(
            retry: (_, _) => null,
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(pendingAdvisor),
              ),
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.production,
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AcademicAnalysisReportScreen(studentId: 's1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Akses Laporan Analisis Diblokir'), findsOneWidget);
        expect(find.text('Ekspor PDF'), findsNothing);
        expect(find.byTooltip('Ekspor PDF'), findsNothing);
      },
    );
  });
}
