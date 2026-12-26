import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/dashboard_screen.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:advisight/features/dashboard/presentation/widgets/dashboard_skeleton_view.dart';
import 'package:advisight/features/dashboard/presentation/widgets/priority_distribution_card.dart';
import 'package:advisight/features/dashboard/presentation/widgets/student_preview_card.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._advisor);

  final AdvisorProfile _advisor;
  bool signOutCalled = false;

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
  Future<void> signOut() async {
    signOutCalled = true;
  }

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
    role: AppUserRole.advisor,
    isEmailVerified: true,
    approvalStatus: AdvisorApprovalStatus.approved,
    assignedRespondentIds: const {'1', '2', '3', '4'},
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'anisa@kampus.ac.id',
  );

  StudentAcademicProfile buildStudent({
    required String id,
    required String name,
    double? gpa,
    double? attendance,
    AttendanceStatus attStatus = AttendanceStatus.complete,
    int completedSemesters = 4,
    double? selfEfficacy,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int answered = 16,
    int totalActive = 16,
  }) {
    final readiness = validator(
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
      nim: '2200$id',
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
    required AuthRepository authRepo,
    required FutureOr<StudentAccessEvaluation<StudentAcademicProfile>> Function(
      Ref ref,
    )
    studentsOverride,
    AppEnvironment env = AppEnvironment.development,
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
          authRepositoryProvider.overrideWithValue(authRepo),
          appEnvironmentConfigProvider.overrideWithValue(
            AppEnvironmentConfig(environment: env),
          ),
          studentAcademicProfilesProvider.overrideWith(studentsOverride),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MainShellScreen(),
        ),
      ),
    );
  }

  Future<void> scrollIntoView(WidgetTester tester, Finder finder) async {
    final scrollable = find.descendant(
      of: find.byType(DashboardScreen),
      matching: find.byType(Scrollable),
    );
    final shellHeight = tester.getSize(find.byType(MainShellScreen)).height;
    for (var i = 0; i < 10; i++) {
      final dy = tester.getCenter(finder).dy;
      if (dy >= 90 && dy <= shellHeight - 90) return;
      final deltaY = dy > shellHeight - 90 ? -350.0 : 350.0;
      await tester.drag(scrollable, Offset(0, deltaY));
      await tester.pumpAndSettle();
    }
  }

  group('Dashboard & Application Shell (FASE 5A)', () {
    testWidgets(
      'displays honest stats, unanalyzed dash state before calculation, and computes Fuzzy priorities accurately on trigger',
      (tester) async {
        final students = [
          // High priority (~75.0)
          buildStudent(
            id: '1',
            name: 'Budi Santoso',
            gpa: 2.30,
            attendance: 65.0,
            selfEfficacy: 2.10,
          ),
          // Medium priority (approx 49.4 / medium)
          buildStudent(
            id: '2',
            name: 'Citra Lestari',
            gpa: 3.20,
            attendance: 83.0,
            selfEfficacy: 3.05,
          ),
          // Low priority (0.0)
          buildStudent(
            id: '3',
            name: 'Dewi Permata',
            gpa: 3.85,
            attendance: 96.0,
            selfEfficacy: 3.80,
          ),
          // Incomplete data (waiting attendance)
          buildStudent(
            id: '4',
            name: 'Eka Wijaya',
            gpa: 3.10,
            attendance: null,
            attStatus: AttendanceStatus.notStarted,
            completedSemesters: 0,
            selfEfficacy: 3.00,
          ),
        ];

        await pumpShell(
          tester,
          size: const Size(390, 844), // Mobile portrait viewport
          authRepo: _FakeAuthRepo(sampleAdvisor),
          studentsOverride: (_) => StudentAccessEvaluation(
            records: students,
            accessMode: StudentAccessMode.adminFull,
            isAdvisorScoped: false,
            noticeMessage: 'Mode development',
          ),
        );
        await tester.pumpAndSettle();

        // Mobile bottom NavigationBar used
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);

        // Role & wording checks (PA-only dashboard view)
        expect(
          find.text('Selamat datang, Dr. Anisa Rahmawati'),
          findsOneWidget,
        );
        expect(find.text('Admin'), findsNothing);

        // Total = 4, Ready = 3, Incomplete = 1; Priorities unanalyzed ("—")
        expect(find.text('Mahasiswa Cakupan PA'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('—'), findsNWidgets(3));
        expect(find.text('Menunggu Absensi: 1'), findsOneWidget);
        expect(find.byType(StudentPreviewCard), findsNothing);

        // Trigger controlled local Fuzzy priority calculation
        await scrollIntoView(tester, find.text('Hitung Prioritas').first);
        await tester.tap(find.text('Hitung Prioritas').first);
        await tester.pumpAndSettle();

        // Now High=1, Medium=1, Low=1, Attention previews show Budi & Citra
        expect(find.byType(PriorityDistributionCard), findsOneWidget);
        expect(find.text('Prioritas Tinggi: 1 (33%)'), findsOneWidget);
        expect(find.text('Perlu Diperhatikan: 1 (33%)'), findsOneWidget);
        expect(find.text('Aman: 1 (33%)'), findsOneWidget);
        expect(find.text('Data Belum Lengkap: 1'), findsOneWidget);

        expect(find.byType(StudentPreviewCard), findsNWidgets(2));
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Citra Lestari'), findsOneWidget);
        expect(find.text('Dewi Permata'), findsNothing);
      },
    );

    testWidgets('shows distinct empty state when 0 students are recorded', (
      tester,
    ) async {
      await pumpShell(
        tester,
        size: const Size(390, 844),
        authRepo: _FakeAuthRepo(sampleAdvisor),
        studentsOverride: (_) => const StudentAccessEvaluation(
          records: [],
          accessMode: StudentAccessMode.adminFull,
          isAdvisorScoped: false,
          noticeMessage: 'Mode development',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum Ada Data Mahasiswa'), findsOneWidget);
      expect(find.text('Belum Ada Mahasiswa Terdata'), findsOneWidget);
      expect(find.text('Hitung Prioritas'), findsNothing);
    });

    testWidgets(
      'distinguishes incomplete-data-only state without low-priority coercion',
      (tester) async {
        final incompleteOnly = [
          buildStudent(
            id: '10',
            name: 'Farhan Malik',
            gpa: null,
            attendance: 85.0,
            selfEfficacy: 3.10,
          ),
        ];

        await pumpShell(
          tester,
          size: const Size(390, 844),
          authRepo: _FakeAuthRepo(sampleAdvisor),
          studentsOverride: (_) => StudentAccessEvaluation(
            records: incompleteOnly,
            accessMode: StudentAccessMode.adminFull,
            isAdvisorScoped: false,
            noticeMessage: 'Mode development',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Menunggu Kelengkapan Data Akademik'), findsOneWidget);
        expect(find.text('IPK Tidak Tersedia: 1'), findsOneWidget);
        expect(find.text('Hitung Prioritas'), findsNothing);
      },
    );

    testWidgets('shows loading skeleton and retries cleanly from error state', (
      tester,
    ) async {
      final completer =
          Completer<StudentAccessEvaluation<StudentAcademicProfile>>();
      var attempts = 0;

      await pumpShell(
        tester,
        size: const Size(390, 844),
        authRepo: _FakeAuthRepo(sampleAdvisor),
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
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(DashboardSkeletonView), findsOneWidget);

      // Fail first load
      completer.completeError(
        const NetworkFailure('Koneksi Supabase sedang bermasalah.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memuat Data Mahasiswa'), findsOneWidget);
      expect(find.text('Koneksi Supabase sedang bermasalah.'), findsOneWidget);

      // Retry recovers cleanly
      await scrollIntoView(tester, find.text('Coba Lagi'));
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('Belum Ada Data Mahasiswa'), findsOneWidget);
    });

    testWidgets(
      'adapts to tablet/desktop NavigationRail, supports Quick Actions, and signs out via PA menu',
      (tester) async {
        final fakeAuth = _FakeAuthRepo(sampleAdvisor);
        await pumpShell(
          tester,
          size: const Size(1100, 800), // Desktop/tablet wide viewport
          authRepo: fakeAuth,
          studentsOverride: (_) => const StudentAccessEvaluation(
            records: [],
            accessMode: StudentAccessMode.adminFull,
            isAdvisorScoped: false,
            noticeMessage: 'Mode development',
          ),
        );
        await tester.pumpAndSettle();

        // Wide viewport uses NavigationRail instead of bottom NavigationBar
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);

        // Quick Action -> Perlu Pendampingan navigates to Mahasiswa tab & sets filter intent
        await scrollIntoView(tester, find.text('Perlu Pendampingan'));
        await tester.tap(find.text('Perlu Pendampingan'));
        await tester.pumpAndSettle();

        final shellContainer = ProviderScope.containerOf(
          tester.element(find.byType(MainShellScreen)),
        );
        expect(shellContainer.read(shellTabIndexProvider), ShellTabs.students);
        expect(
          shellContainer.read(studentListFilterIntentProvider),
          StudentListFilterIntent.needsAttention,
        );

        // Return to Dashboard via NavigationRail
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();
        expect(shellContainer.read(shellTabIndexProvider), ShellTabs.dashboard);

        // Open Quick Action -> Profil Dosen PA
        await scrollIntoView(tester, find.text('Profil Dosen PA'));
        await tester.tap(find.text('Profil Dosen PA'));
        await tester.pumpAndSettle();
        expect(shellContainer.read(shellTabIndexProvider), ShellTabs.profile);

        // Sign out via AppBar profile popup menu
        await tester.tap(find.byTooltip('Menu Profil Akun'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keluar dari Akun').last);
        await tester.pumpAndSettle();
        expect(find.text('Keluar dari Akun?'), findsOneWidget);

        await tester.tap(find.text('Keluar'));
        await tester.pumpAndSettle();
        expect(fakeAuth.signOutCalled, isTrue);
      },
    );
  });
}
