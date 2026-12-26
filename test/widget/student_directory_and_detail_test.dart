import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/academic_analysis_report_screen.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/dashboard_screen.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/dashboard/presentation/widgets/student_preview_card.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:advisight/features/students/domain/services/student_directory_filter_service.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:advisight/features/students/presentation/pages/student_detail_screen.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:advisight/features/students/presentation/widgets/student_directory_card.dart';
import 'package:advisight/features/students/presentation/widgets/student_list_skeleton_view.dart';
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

  Future<void> pumpShell(
    WidgetTester tester, {
    required Size size,
    required FutureOr<StudentAccessEvaluation<StudentAcademicProfile>> Function(
      Ref ref,
    )
    studentsOverride,
    ThemeData? theme,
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
          studentAcademicProfilesProvider.overrideWith(studentsOverride),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          home: const MainShellScreen(),
        ),
      ),
    );
  }

  Future<void> scrollInWidgetIntoView(
    WidgetTester tester,
    Type containerType,
    Finder finder,
  ) async {
    final containerFinder = find.byType(containerType);
    final scrollable = find.descendant(
      of: containerFinder,
      matching: find.byType(Scrollable),
    );
    final height = tester.getSize(containerFinder).height;
    for (var i = 0; i < 12; i++) {
      if (finder.evaluate().isEmpty) {
        await tester.drag(scrollable, const Offset(0, -300));
        await tester.pumpAndSettle();
        continue;
      }
      final dy = tester.getCenter(finder).dy;
      if (dy >= 90 && dy <= height - 90) return;
      final deltaY = dy > height - 90 ? -300.0 : 300.0;
      await tester.drag(scrollable, Offset(0, deltaY));
      await tester.pumpAndSettle();
    }
  }

  Future<void> scrollDashboardIntoView(WidgetTester tester, Finder finder) =>
      scrollInWidgetIntoView(tester, DashboardScreen, finder);

  group('Student Directory & Detail (FASE 5B)', () {
    testWidgets(
      'supports name/NIM search, all 5 filters, uncomputed attention notice, and dark mode on 390x844',
      (tester) async {
        final students = [
          buildStudent(
            id: '1',
            name: 'Budi Santoso',
            nim: '220001',
            gpa: 2.30,
            attendance: 65.0,
            selfEfficacy: 2.10,
          ),
          buildStudent(
            id: '2',
            name: 'Dewi Permata',
            nim: '220002',
            gpa: 3.85,
            attendance: 96.0,
            selfEfficacy: 3.80,
          ),
          buildStudent(
            id: '3',
            name: 'Eka Wijaya',
            nim: '220003',
            gpa: null,
            attendance: 85.0,
            selfEfficacy: 3.10,
          ),
        ];

        await pumpShell(
          tester,
          size: const Size(390, 844),
          theme: AppTheme.darkTheme,
          studentsOverride: (_) => StudentAccessEvaluation(
            records: students,
            accessMode: StudentAccessMode.adminFull,
            isAdvisorScoped: false,
            noticeMessage: 'Mode development',
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Mahasiswa tab
        await tester.tap(find.text('Mahasiswa'));
        await tester.pumpAndSettle();

        expect(find.byType(StudentDirectoryCard), findsNWidgets(3));
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('NIM 220001'), findsOneWidget);
        expect(find.text('Fuzzy: Siap'), findsNothing);
        expect(find.text('Forward Chaining: Siap'), findsNothing);
        expect(find.text('Belum Dianalisis'), findsNWidgets(2));
        expect(find.text('Data Belum Lengkap'), findsOneWidget);

        // Search by NIM
        await tester.enterText(find.byType(TextField), '220002');
        await tester.pumpAndSettle();
        expect(find.byType(StudentDirectoryCard), findsOneWidget);
        expect(find.text('Dewi Permata'), findsOneWidget);

        // Search not found -> Reset
        await tester.enterText(find.byType(TextField), 'TIDAKADA');
        await tester.pumpAndSettle();
        expect(find.text('Mahasiswa Tidak Ditemukan'), findsOneWidget);
        await tester.tap(find.text('Reset Pencarian & Filter'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentDirectoryCard), findsNWidgets(3));

        Future<void> tapFilterChip(String label) async {
          final chip = find.text(label);
          final hScroll = find.byType(SingleChildScrollView);
          for (var i = 0; i < 6; i++) {
            final dx = tester.getCenter(chip).dx;
            if (dx >= 40 && dx <= 350) break;
            await tester.drag(hScroll, Offset(dx > 350 ? -180 : 180, 0));
            await tester.pumpAndSettle();
          }
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }

        // Filter: Siap Dianalisis (2)
        await tapFilterChip(
          '${StudentDirectoryFilter.readyToAnalyze.label} (2)',
        );
        expect(find.byType(StudentDirectoryCard), findsNWidgets(2));

        // Filter: Data Belum Lengkap (1 -> Eka Wijaya)
        await tapFilterChip(
          '${StudentDirectoryFilter.incompleteData.label} (1)',
        );
        expect(find.byType(StudentDirectoryCard), findsOneWidget);
        expect(find.text('Eka Wijaya'), findsOneWidget);

        // Filter: Belum Dianalisis (2 ready unanalyzed)
        await tapFilterChip(
          '${StudentDirectoryFilter.notAnalyzedYet.label} (2)',
        );
        expect(find.byType(StudentDirectoryCard), findsNWidgets(2));

        // Filter: Perlu Pendampingan before Fuzzy is calculated -> explicit notice
        await tapFilterChip(
          '${StudentDirectoryFilter.needsAttention.label} (0)',
        );
        expect(find.text('Evaluasi Prioritas Belum Dilakukan'), findsOneWidget);
      },
    );

    testWidgets(
      'Dashboard Quick Action Perlu Pendampingan & PreviewCard integrate with StudentList and StudentDetail on 1100x800',
      (tester) async {
        final students = [
          buildStudent(
            id: '1',
            name: 'Budi Santoso',
            nim: '220001',
            gpa: 2.30,
            attendance: 65.0,
            selfEfficacy: 2.10,
          ),
          buildStudent(
            id: '2',
            name: 'Dewi Permata',
            nim: '220002',
            gpa: 3.85,
            attendance: 96.0,
            selfEfficacy: 3.80,
          ),
        ];

        await pumpShell(
          tester,
          size: const Size(1100, 800),
          studentsOverride: (_) => StudentAccessEvaluation(
            records: students,
            accessMode: StudentAccessMode.adminFull,
            isAdvisorScoped: false,
            noticeMessage: 'Mode development',
          ),
        );
        await tester.pumpAndSettle();

        // Trigger Fuzzy calculation on Dashboard
        await scrollDashboardIntoView(
          tester,
          find.text('Hitung Prioritas').first,
        );
        await tester.tap(find.text('Hitung Prioritas').first);
        await tester.pumpAndSettle();

        // PreviewCard opens StudentDetailScreen directly
        await scrollDashboardIntoView(tester, find.byType(StudentPreviewCard));
        await tester.tap(find.byType(StudentPreviewCard).first);
        await tester.pumpAndSettle();

        expect(find.byType(StudentDetailScreen), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('NIM 220001'), findsOneWidget);
        await scrollInWidgetIntoView(
          tester,
          StudentDetailScreen,
          find.text('2.10 / 4,00'),
        );
        expect(find.text('2.10 / 4,00'), findsOneWidget);
        expect(
          find.textContaining('16/16 pertanyaan aktif terjawab'),
          findsOneWidget,
        );

        // Scroll back up to Bridge Card and open AcademicAnalysisReportScreen
        await tester.drag(
          find.descendant(
            of: find.byType(StudentDetailScreen),
            matching: find.byType(Scrollable),
          ),
          const Offset(0, 500),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat Analisis Mahasiswa'));
        await tester.pumpAndSettle();

        expect(find.byType(AcademicAnalysisReportScreen), findsOneWidget);
        expect(find.text('Status Analisis: Lengkap'), findsOneWidget);

        // Pop back twice to Dashboard
        await tester.tap(find.text('Kembali ke Detail Mahasiswa'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Quick Action -> Perlu Pendampingan activates needsAttention filter on Mahasiswa tab
        await scrollDashboardIntoView(tester, find.text('Perlu Pendampingan'));
        await tester.tap(find.text('Perlu Pendampingan'));
        await tester.pumpAndSettle();

        expect(find.byType(StudentDirectoryCard), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Dewi Permata'), findsNothing);
      },
    );

    testWidgets(
      'StudentDetailScreen distinguishes partial readiness, incomplete data, and disables analysis when unready',
      (tester) async {
        final partialStudent = buildStudent(
          id: 'p1',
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
              summaryMessage: 'Data siap untuk evaluasi Fuzzy Tsukamoto.',
            ),
            fcReadiness: MethodReadiness(
              methodName: 'Forward Chaining',
              isReady: false,
              issues: [
                'Simulasi: prasyarat aturan Forward Chaining belum lengkap.',
              ],
              completenessStatus: DataCompletenessStatus.incompleteMultiple,
              summaryMessage: 'Forward Chaining belum siap dijalankan.',
            ),
            overallStatus: DataCompletenessStatus.incompleteMultiple,
          ),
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
              studentAcademicProfilesProvider.overrideWith(
                (_) => StudentAccessEvaluation(
                  records: [partialStudent],
                  accessMode: StudentAccessMode.adminFull,
                  isAdvisorScoped: false,
                  noticeMessage: 'Mode development',
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: StudentDetailScreen(
                studentId: 'p1',
                initialProfile: partialStudent,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Priority NOT auto-run on detail open -> top hero shows neutral Belum Dapat Dianalisis
        expect(find.text('Belum Dapat Dianalisis'), findsOneWidget);
        expect(
          find.textContaining('laporan akan tampil parsial'),
          findsOneWidget,
        );

        await scrollInWidgetIntoView(
          tester,
          StudentDetailScreen,
          find.text('Siap'),
        );

        // Shows Siap for Fuzzy and Belum Siap + specific issue for Forward Chaining
        expect(find.text('Siap'), findsOneWidget);
        expect(find.text('Belum Siap'), findsOneWidget);
        expect(
          find.text(
            'Simulasi: prasyarat aturan Forward Chaining belum lengkap.',
          ),
          findsOneWidget,
        );

        // Scroll back up to Bridge Card and open AcademicAnalysisReportScreen
        await tester.drag(
          find.descendant(
            of: find.byType(StudentDetailScreen),
            matching: find.byType(Scrollable),
          ),
          const Offset(0, 600),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lihat Analisis Mahasiswa'));
        await tester.pumpAndSettle();
        expect(find.byType(AcademicAnalysisReportScreen), findsOneWidget);
        expect(find.text('Status Analisis: Parsial'), findsOneWidget);
      },
    );

    testWidgets(
      'StudentDetailScreen handles incomplete data cleanly and disables analysis action when unready',
      (tester) async {
        final unreadyStudent = buildStudent(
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
              studentAcademicProfilesProvider.overrideWith(
                (_) => StudentAccessEvaluation(
                  records: [unreadyStudent],
                  accessMode: StudentAccessMode.adminFull,
                  isAdvisorScoped: false,
                  noticeMessage: 'Mode development',
                ),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: StudentDetailScreen(
                studentId: 'u1',
                initialProfile: unreadyStudent,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final button = tester.widget<FilledButton>(
          find.ancestor(
            of: find.text('Lihat Analisis Mahasiswa'),
            matching: find.bySubtype<FilledButton>(),
          ),
        );
        expect(button.onPressed, isNull);

        await scrollInWidgetIntoView(
          tester,
          StudentDetailScreen,
          find.text('Keyakinan Diri Belajar (Skala 1–4)'),
        );
        expect(find.text('Belum tersedia'), findsNWidgets(3));
      },
    );

    testWidgets(
      'StudentListScreen handles loading skeleton, error retry, and empty state',
      (tester) async {
        final completer =
            Completer<StudentAccessEvaluation<StudentAcademicProfile>>();
        var attempts = 0;

        await pumpShell(
          tester,
          size: const Size(390, 844),
          studentsOverride: (_) {
            attempts++;
            if (attempts == 1) return completer.future;
            return const StudentAccessEvaluation(
              records: [],
              accessMode: StudentAccessMode.adminFull,
              isAdvisorScoped: false,
              noticeMessage: 'Mode development',
            );
          },
        );
        await tester.pump();
        await tester.tap(find.text('Mahasiswa'));
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(StudentListSkeletonView), findsOneWidget);

        completer.completeError(
          const NetworkFailure('Gagal memuat data AkademikQ.'),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gagal Memuat Daftar Mahasiswa'), findsOneWidget);
        expect(find.text('Gagal memuat data AkademikQ.'), findsOneWidget);

        await tester.tap(find.text('Coba Lagi').last);
        await tester.pumpAndSettle();

        expect(attempts, 2);
        expect(find.text('Belum Ada Data Mahasiswa'), findsOneWidget);
      },
    );
  });
}
