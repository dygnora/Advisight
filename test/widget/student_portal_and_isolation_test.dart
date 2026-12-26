import 'dart:async';

import 'package:advisight/app.dart';
import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/academic_analysis_report_screen.dart';
import 'package:advisight/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:advisight/features/admin/domain/entities/admin_management_models.dart';
import 'package:advisight/features/admin/presentation/providers/admin_providers.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:advisight/features/student_portal/presentation/pages/student_portal_screen.dart';
import 'package:advisight/features/students/data/datasources/student_academic_remote_datasource.dart';
import 'package:advisight/features/students/domain/entities/instrument_reference.dart';
import 'package:advisight/features/students/presentation/pages/student_detail_screen.dart';
import 'package:advisight/features/students/presentation/pages/student_list_screen.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MultiRoleSwitchAuthRepo implements AuthRepository {
  _MultiRoleSwitchAuthRepo(this.accounts);

  final Map<String, AdvisorProfile> accounts;
  final _controller = StreamController<bool>.broadcast();
  AdvisorProfile? _active;

  @override
  bool get isAuthenticated => _active != null;

  @override
  String? get currentUserId => _active?.id;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _active;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async {
    _active = accounts[email.trim().toLowerCase()];
    _controller.add(true);
    return _active!;
  }

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async {
    _active = accounts[nim.trim()];
    _controller.add(true);
    return _active!;
  }

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_active != null) {
      _active = _active!.copyWith(
        initialPasswordChangeRecommended: false,
        passwordChangedAt: DateTime.utc(2026, 12, 25),
      );
    }
    return DateTime.utc(2026, 12, 25);
  }

  @override
  Future<void> signOut() async {
    _active = null;
    _controller.add(false);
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

  void setActive(AdvisorProfile? profile) {
    _active = profile;
    _controller.add(profile != null);
  }

  void dispose() => _controller.close();
}

class _TwoStudentRemoteDataSource implements StudentAcademicRemoteDataSource {
  @override
  Future<AcademicRawBundle> fetchAcademicRawBundle() async {
    return AcademicRawBundle(
      summaryRows: [
        {
          'respondent_id': 'stu-a',
          'respondent_code': 'RSP-001',
          'full_name': 'Aulia Putri',
          'nim': '1124160001',
          'class_type': 'Malam',
          'cohort_year': 2024,
          'study_program_id': 'sp-1',
          'concentration_id': 'conc-1',
          'assessment_submission_id': null,
          'instrument_id': null,
          'gpa': 2.25,
          'assessment_status': null,
          'completed_semesters': 4,
          'attendance_average': 72.0,
          'attendance_completion_status': 'COMPLETE',
        },
        {
          'respondent_id': 'stu-b',
          'respondent_code': 'RSP-002',
          'full_name': 'Bima Rahmat',
          'nim': '1124160002',
          'class_type': 'Shift',
          'cohort_year': 2024,
          'study_program_id': 'sp-1',
          'concentration_id': 'conc-1',
          'assessment_submission_id': null,
          'instrument_id': null,
          'gpa': 3.70,
          'assessment_status': null,
          'completed_semesters': 4,
          'attendance_average': 95.0,
          'attendance_completion_status': 'COMPLETE',
        },
      ],
      studyProgramRows: const [
        {'id': 'sp-1', 'name': 'Teknik Informatika'},
      ],
      concentrationRows: const [
        {'id': 'conc-1', 'name': 'Software Engineering'},
      ],
      questionRows: const [],
      answerOptionRows: const [],
      assessmentAnswerRows: const [],
    );
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async => null;
}

class _StubAdminRemoteDataSource implements AdminRemoteDataSource {
  @override
  Future<void> approveAdvisor(String advisorUserId) async {}

  @override
  Future<void> assignStudentsToAdvisor({
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  }) async {}

  @override
  Future<List<AdminAdvisorAccount>> fetchAdvisors() async => const [];

  @override
  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates() async =>
      const [];

  @override
  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    String? advisorId,
    String? respondentId,
  }) async => const [];

  @override
  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts() async =>
      const [];

  @override
  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents() async =>
      const [];

  @override
  Future<StudentProvisioningResult> provisionStudentAccount(
    StudentProvisioningRequest request,
  ) => throw UnimplementedError();

  @override
  Future<StudentProvisioningResult> activateStudentAccountsBulk(
    List<String> respondentIds,
  ) => throw UnimplementedError();

  @override
  Future<void> rejectAdvisor(
    String advisorUserId, {
    required String reason,
  }) async {}

  @override
  Future<void> setAdvisorStatus(
    String advisorUserId, {
    required AdvisorApprovalStatus status,
    String? reason,
  }) async {}

  @override
  Future<void> deleteAdvisor({
    required String advisorUserId,
    required String adminPassword,
  }) async {}

  @override
  Future<void> resetManagedUserPassword({
    required String targetUserId,
    required String newPassword,
  }) async {}

  @override
  Future<void> transferStudentAdvisor({
    required String respondentId,
    required String newAdvisorId,
    String? note,
  }) async {}

  @override
  Future<void> unassignStudentAdvisor({
    required String respondentId,
    String? note,
  }) async {}
}

void main() {
  final admin = AdvisorProfile(
    id: 'adm-1',
    fullName: 'Admin Utama',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'admin@kampus.ac.id',
  );

  final advisorPa = AdvisorProfile(
    id: 'pa-1',
    fullName: 'Dosen PA Bimbingan B',
    role: AppUserRole.advisor,
    isEmailVerified: true,
    approvalStatus: AdvisorApprovalStatus.approved,
    assignedRespondentIds: {'stu-b'},
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'pa@kampus.ac.id',
  );

  final studentA = AdvisorProfile(
    id: 'user-stu-a',
    fullName: 'Aulia Putri',
    role: AppUserRole.student,
    linkedRespondentId: 'stu-a',
    isStudentAccountActive: true,
    loginNim: '1124160001',
    initialPasswordChangeRecommended: true,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final unlinkedStudent = studentA.copyWith(isStudentAccountActive: false);

  testWidgets(
    'StudentPortalShellScreen renders personal academic data, marks missing Self-Efficacy as Belum tersedia, and isolates from directory/admin',
    (tester) async {
      final authRepo = _MultiRoleSwitchAuthRepo({'aulia@kampus.ac.id': studentA});
      authRepo.setActive(studentA);
      addTearDown(authRepo.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(
              _TwoStudentRemoteDataSource(),
            ),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(environment: AppEnvironment.development),
            ),
          ],
          child: const AdvisightApp(skipSplash: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StudentPortalShellScreen), findsOneWidget);
      expect(find.byType(MainShellScreen), findsNothing);
      expect(find.text('Aulia Putri'), findsOneWidget);
      expect(find.text('2.25'), findsOneWidget);
      expect(find.text('72.00%'), findsOneWidget);
      expect(find.text('Keyakinan Diri'), findsOneWidget);
      expect(find.text('Belum tersedia'), findsOneWidget); // SE null, never 0
      expect(find.text('Bima Rahmat'), findsNothing);
      expect(find.text('Manajemen'), findsNothing);
      expect(find.text('Mahasiswa'), findsAtLeastNWidgets(1)); // badge only
    },
  );

  testWidgets('Unlinked student is blocked fail-closed without rendering data', (
    tester,
  ) async {
    final authRepo = _MultiRoleSwitchAuthRepo({});
    authRepo.setActive(unlinkedStudent);
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          studentAcademicRemoteDataSourceProvider.overrideWithValue(
            _TwoStudentRemoteDataSource(),
          ),
        ],
        child: const AdvisightApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Akses Mahasiswa Belum Aktif'), findsOneWidget);
    expect(find.text('Aulia Putri'), findsNothing);
  });

  testWidgets(
    'Direct navigation to StudentListScreen, other StudentDetailScreen, or other AcademicAnalysisReportScreen is blocked for Student role',
    (tester) async {
      final authRepo = _MultiRoleSwitchAuthRepo({'aulia@kampus.ac.id': studentA});
      authRepo.setActive(studentA);
      addTearDown(authRepo.dispose);

      // 1. Directory blocked
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
          child: const MaterialApp(home: Scaffold(body: StudentListScreen())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akses Direktori Dibatasi'), findsOneWidget);

      // 2. Other student's detail blocked
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
          child: const MaterialApp(
            home: StudentDetailScreen(studentId: 'stu-b'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akses Data Mahasiswa Dibatasi'), findsOneWidget);

      // 3. Other student's report blocked
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(authRepo)],
          child: const MaterialApp(
            home: AcademicAnalysisReportScreen(studentId: 'stu-b'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akses Laporan Analisis Dibatasi'), findsOneWidget);
    },
  );

  testWidgets(
    'Switching Admin -> PA -> Student cleanly isolates tabs, caches, and student scopes',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final authRepo = _MultiRoleSwitchAuthRepo({
        'admin@kampus.ac.id': admin,
        'pa@kampus.ac.id': advisorPa,
        'aulia@kampus.ac.id': studentA,
      });
      authRepo.setActive(admin);
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          studentAcademicRemoteDataSourceProvider.overrideWithValue(
            _TwoStudentRemoteDataSource(),
          ),
          adminRemoteDataSourceProvider.overrideWithValue(
            _StubAdminRemoteDataSource(),
          ),
          appEnvironmentConfigProvider.overrideWithValue(
            const AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AdvisightApp(skipSplash: true),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Admin sees both students + Manajemen tab
      expect(find.text('Manajemen'), findsOneWidget);
      await tester.tap(find.text('Mahasiswa'));
      await tester.pumpAndSettle();
      expect(find.text('Aulia Putri'), findsOneWidget);
      expect(find.text('Bima Rahmat'), findsOneWidget);

      await tester.tap(find.text('Manajemen'));
      await tester.pumpAndSettle();
      expect(container.read(shellTabIndexProvider), ShellTabs.adminManagement);

      // 2. Logout Admin & Login PA -> resets tab to 0, hides Manajemen, scopes strictly to stu-b
      await authRepo.signOut();
      await tester.pumpAndSettle();
      expect(container.read(shellTabIndexProvider), 0);

      authRepo.setActive(advisorPa);
      await tester.pumpAndSettle();
      expect(find.text('Manajemen'), findsNothing);
      await tester.tap(find.text('Mahasiswa'));
      await tester.pumpAndSettle();
      expect(find.text('Bima Rahmat'), findsOneWidget);
      expect(find.text('Aulia Putri'), findsNothing);

      // 3. Logout PA & Login Student -> opens StudentPortalShellScreen strictly with stu-a
      await authRepo.signOut();
      await tester.pumpAndSettle();
      authRepo.setActive(studentA);
      await tester.pumpAndSettle();
      expect(find.byType(StudentPortalShellScreen), findsOneWidget);
      expect(find.text('Aulia Putri'), findsOneWidget);
      expect(find.text('Bima Rahmat'), findsNothing);
    },
  );

  testWidgets(
    'StudentPortalShellScreen displays first-login password reminder without lockout and updates state after password change',
    (tester) async {
      final authRepo = _MultiRoleSwitchAuthRepo({'1124160001': studentA});
      authRepo.setActive(studentA);
      addTearDown(authRepo.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(authRepo),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(
              _TwoStudentRemoteDataSource(),
            ),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(environment: AppEnvironment.development),
            ),
          ],
          child: const AdvisightApp(skipSplash: true),
        ),
      );
      await tester.pumpAndSettle();

      // Reminder shown but dashboard content remains accessible
      expect(find.text('Segera Ganti Kata Sandi Awal Anda'), findsOneWidget);
      expect(find.text('Aulia Putri'), findsOneWidget);

      // Click Nanti Saja -> banner closes locally, DB status in Profil remains unverified
      await tester.tap(find.text('Nanti Saja'));
      await tester.pumpAndSettle();
      expect(find.text('Segera Ganti Kata Sandi Awal Anda'), findsNothing);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Kata Sandi Awal (NIM) Belum Diubah'), findsOneWidget);

      // Open change password dialog & reject same-as-NIM password
      await tester.tap(find.text('Ganti Password Sekarang'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kata Sandi Saat Ini'),
        '1124160001',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kata Sandi Baru'),
        'BaruAman2026',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Konfirmasi Kata Sandi Baru'),
        'BaruAman2026',
      );
      await tester.tap(find.text('Simpan Kata Sandi'));
      await tester.pumpAndSettle();

      // Profile status updated directly from backend source
      expect(find.text('Kata Sandi Pribadi Sudah Aktif'), findsOneWidget);
      // Profil Mahasiswa bersifat view-only (tidak ada tombol Ubah Nama)
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Nama'), findsNothing);
    },
  );
}
