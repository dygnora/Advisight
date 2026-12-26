import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/technical_diagnostics_screen.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/academic_analysis_providers.dart';
import 'package:advisight/features/academic_analysis/presentation/widgets/fuzzy_membership_curve_chart.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/profile/presentation/pages/profile_settings_screen.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedStudentSelectionNotifier extends SelectedStudentIdNotifier {
  _FixedStudentSelectionNotifier(this._id);
  final String _id;

  @override
  String? build() => _id;
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._advisor);

  AdvisorProfile? _advisor;

  @override
  bool get isAuthenticated => _advisor != null;

  @override
  String? get currentUserId => _advisor?.id;

  @override
  Stream<bool> watchAuthenticatedState() => Stream.value(_advisor != null);

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _advisor;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => _advisor!;

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => _advisor!;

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
  }) async {
    _advisor = _advisor!.copyWith(fullName: fullName.trim());
    return _advisor!;
  }
}

void main() {
  final adminUser = AdvisorProfile(
    id: 'adm-1',
    fullName: 'Dr. Hendra Wijaya',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'hendra@kampus.ac.id',
  );

  final advisorUser = AdvisorProfile(
    id: 'adv-1',
    fullName: 'Dosen PA Uji',
    role: AppUserRole.advisor,
    approvalStatus: AdvisorApprovalStatus.approved,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'dosen@kampus.ac.id',
  );

  group('TechnicalDiagnosticsScreen & Profile Dev Link', () {
    testWidgets(
      'blocks direct access in production mode and for non-admin users',
      (tester) async {
        // 1. Production mode with Admin
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.production,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TechnicalDiagnosticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Diagnostik Dibatasi'), findsOneWidget);
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsNothing);

        // 2. Development mode with non-admin (Dosen PA)
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(advisorUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TechnicalDiagnosticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Diagnostik Dibatasi'), findsOneWidget);
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsNothing);
      },
    );

    testWidgets(
      'renders non-secret Fuzzy (27 rules) and Forward Chaining (R01-R16) diagnostics for Admin in dev mode and opens from ProfileSettingsScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: ProfileSettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final devButton = find.text('Diagnostik Teknis Internal (Dev)');
        await tester.scrollUntilVisible(
          devButton,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(devButton, findsOneWidget);

        await tester.tap(devButton);
        await tester.pumpAndSettle();

        expect(find.byType(TechnicalDiagnosticsScreen), findsOneWidget);
        expect(find.text('Diagnostik Teknis (Internal)'), findsOneWidget);
        expect(find.byType(FuzzyVariableCurveChart), findsAtLeastNWidgets(1));
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Aturan aktif: 16 aturan (R01–R16)'),
          300,
          scrollable: find.descendant(
            of: find.byType(TechnicalDiagnosticsScreen),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.textContaining('Aturan aktif: 16 aturan (R01–R16)'),
          findsOneWidget,
        );
        // Clean colored plain-text IF / AND / THEN rules, no R17-R21 inactive note, zero underscores
        expect(find.textContaining('IF '), findsAtLeastNWidgets(1));
        expect(find.textContaining(' AND '), findsAtLeastNWidgets(1));
        expect(find.textContaining(' THEN '), findsAtLeastNWidgets(1));
        expect(find.textContaining('R17–R21'), findsNothing);
        expect(find.textContaining('nonaktif'), findsNothing);
        expect(find.textContaining('_'), findsNothing);
        expect(find.textContaining('SUPABASE_ANON_KEY'), findsNothing);
      },
    );

    testWidgets(
      'renders structured 3-stage Fuzzy trace (Fuzzifikasi, Inferensi, Defuzzifikasi) and underscore-free FC trace when student report is selected',
      (tester) async {
        const validator = ValidateAcademicReadinessUseCase();
        final readiness = validator(
          const AcademicMetricsInput(
            gpa: 2.30,
            assessmentStatus: AssessmentStatus.locked,
            completedSemesters: 4,
            attendanceAverage: 68.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 2.10,
            answeredQuestionsCount: 16,
            totalActiveQuestionsCount: 16,
          ),
        );
        final profile = StudentAcademicProfile(
          respondentId: 'stu-diag-1',
          respondentCode: 'RESP-DIAG-1',
          fullName: 'Raka Pratama',
          nim: '220099',
          classType: ClassType.reguler,
          cohortYear: 2022,
          studyProgramId: 'sp-1',
          studyProgramName: 'Teknik Informatika',
          concentrationId: 'c-1',
          concentrationName: 'Sistem Cerdas',
          gpa: 2.30,
          assessmentStatus: AssessmentStatus.locked,
          completedSemesters: 4,
          attendanceAverage: 68.0,
          attendanceCompletionStatus: AttendanceStatus.complete,
          selfEfficacyScore: 2.10,
          answeredQuestionsCount: 16,
          totalActiveQuestionsCount: 16,
          readiness: readiness,
        );
        final report = (await tester.runAsync(
          () => RunAcademicAnalysisUseCase().call(
            profile,
            analyzedAt: DateTime.utc(2026, 12, 17),
          ),
        ))!;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
              selectedStudentIdProvider.overrideWith(
                () => _FixedStudentSelectionNotifier('stu-diag-1'),
              ),
              academicAnalysisByStudentIdProvider('stu-diag-1')
                  .overrideWith((ref) async => report),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TechnicalDiagnosticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Raka Pratama (NIM 220099)'),
          findsOneWidget,
        );
        expect(find.text('1. FUZZIFIKASI'), findsOneWidget);
        expect(find.text('2. INFERENSI'), findsOneWidget);
        expect(find.text('3. DEFUZZIFIKASI'), findsOneWidget);
        expect(find.text('1. FAKTA AWAL'), findsOneWidget);
        expect(
          find.text('2. ITERASI PENALARAN (IF – AND – THEN)'),
          findsOneWidget,
        );
        expect(
          find.text('3. HASIL WORKING MEMORY & REKOMENDASI'),
          findsOneWidget,
        );
        expect(find.byType(FuzzyVariableCurveChart), findsNWidgets(3));
        expect(find.byType(FuzzyConsequentCurveChart), findsOneWidget);
        expect(find.textContaining('_'), findsNothing);
      },
    );

    testWidgets(
      'hides Diagnostik Teknis Internal link completely in ProfileSettingsScreen during production mode',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.production,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: ProfileSettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Diagnostik Teknis Internal (Dev)'), findsNothing);
      },
    );

    testWidgets(
      'ProfileSettingsScreen allows Admin/PA to edit full name and hides dev-mode & tagline card',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: ProfileSettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(AppConstants.appTagline), findsNothing);
        expect(find.textContaining('Mode Pengembangan'), findsNothing);
        expect(find.text('Dr. Hendra Wijaya'), findsOneWidget);
        expect(find.text('Ubah Nama'), findsOneWidget);

        await tester.tap(find.text('Ubah Nama'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Lengkap'),
          'Admin Baru Terverifikasi',
        );
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(find.text('Admin Baru Terverifikasi'), findsOneWidget);
      },
    );
  });
}
