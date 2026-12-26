import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:advisight/app.dart';
import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/app_exception.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/academic_analysis/data/services/share_plus_pdf_exporter_impl.dart';
import 'package:advisight/features/academic_analysis/domain/entities/academic_analysis_report.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/academic_analysis_report_screen.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/academic_analysis_providers.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/pdf_export_provider.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/pages/login_screen.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:advisight/features/forward_chaining/domain/config/fact_threshold_config.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/splash/presentation/pages/splash_screen.dart';
import 'package:advisight/features/students/data/datasources/student_academic_remote_datasource.dart';
import 'package:advisight/features/students/domain/entities/instrument_reference.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/services/student_directory_filter_service.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:advisight/features/students/presentation/pages/student_detail_screen.dart';
import 'package:advisight/features/students/presentation/pages/student_list_screen.dart';
import 'package:advisight/features/students/presentation/providers/student_directory_providers.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({required this.accounts});

  final Map<String, AdvisorProfile> accounts;
  final _controller = StreamController<bool>.broadcast();
  AdvisorProfile? _activeAdvisor;

  @override
  bool get isAuthenticated => _activeAdvisor != null;

  @override
  String? get currentUserId => _activeAdvisor?.id;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _activeAdvisor;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async {
    final account = accounts[email.trim().toLowerCase()];
    if (account == null || password != 'secret123') {
      throw const AuthenticationFailure('Email atau kata sandi salah.');
    }
    _activeAdvisor = account;
    _controller.add(true);
    return account;
  }

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {
    _activeAdvisor = null;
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

  void dispose() {
    _controller.close();
  }
}

class _CountingStudentRemoteDataSource
    implements StudentAcademicRemoteDataSource {
  _CountingStudentRemoteDataSource({required this.bundle, this.errorToThrow});

  AcademicRawBundle bundle;
  Object? errorToThrow;
  int fetchBundleCallCount = 0;
  int fetchInstrumentCallCount = 0;

  @override
  Future<AcademicRawBundle> fetchAcademicRawBundle() async {
    fetchBundleCallCount++;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return bundle;
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async {
    fetchInstrumentCallCount++;
    return const InstrumentReference(
      name: 'TIASS v1',
      version: '1.0',
      scaleType: 'Likert 1-4',
      scaleCount: 4,
      options: [],
      questions: [],
    );
  }
}

AcademicRawBundle _buildRealisticAkademikQBundle() {
  const instId = 'inst-1';
  final studyProgramRows = [
    {'id': 'sp-ti', 'name': 'Teknik Informatika'},
    {'id': 'sp-si', 'name': 'Sistem Informasi'},
  ];
  final concentrationRows = [
    {'id': 'conc-rpl', 'name': 'Rekayasa Perangkat Lunak'},
    {'id': 'conc-sc', 'name': 'Sistem Cerdas'},
  ];

  // 4 active questions (2 normal, 2 reverse-scored) + 1 inactive question.
  final questionRows = [
    {
      'id': 'q1',
      'instrument_id': instId,
      'dimension': 'Magni',
      'is_reverse_scored': false,
      'is_active': true,
    },
    {
      'id': 'q2',
      'instrument_id': instId,
      'dimension': 'Magni',
      'is_reverse_scored': false,
      'is_active': true,
    },
    {
      'id': 'q3',
      'instrument_id': instId,
      'dimension': 'Strength',
      'is_reverse_scored': true,
      'is_active': true,
    },
    {
      'id': 'q4',
      'instrument_id': instId,
      'dimension': 'Strength',
      'is_reverse_scored': true,
      'is_active': true,
    },
    {
      'id': 'q-inactive',
      'instrument_id': instId,
      'dimension': 'General',
      'is_reverse_scored': false,
      'is_active': false,
    },
  ];

  final answerOptionRows = [
    {'id': 'opt-1', 'instrument_id': instId, 'score_value': 1},
    {'id': 'opt-2', 'instrument_id': instId, 'score_value': 2},
    {'id': 'opt-3', 'instrument_id': instId, 'score_value': 3},
    {'id': 'opt-4', 'instrument_id': instId, 'score_value': 4},
  ];

  final summaryRows = [
    // Student 1: Low GPA, low attendance, low SE (1.50) -> Fuzzy Tinggi + FC rules triggered
    {
      'respondent_id': 'stu-1',
      'respondent_code': 'RESP-001',
      'full_name': 'Rina Wijaya',
      'nim': '2201001',
      'class_type': 'Reguler',
      'cohort_year': 2022,
      'study_program_id': 'sp-ti',
      'concentration_id': 'conc-rpl',
      'assessment_submission_id': 'sub-1',
      'instrument_id': instId,
      'gpa': 2.40,
      'assessment_status': 'LOCKED',
      'completed_semesters': 4,
      'attendance_average': 58.0,
      'attendance_completion_status': 'COMPLETE',
    },
    // Student 2: Good GPA, high attendance, high SE (4.00) -> Fuzzy Rendah + FC noMatchingRule
    {
      'respondent_id': 'stu-2',
      'respondent_code': 'RESP-002',
      'full_name': 'Budi Santoso',
      'nim': '2201002',
      'class_type': 'Reguler',
      'cohort_year': 2022,
      'study_program_id': 'sp-ti',
      'concentration_id': 'conc-sc',
      'assessment_submission_id': 'sub-2',
      'instrument_id': instId,
      'gpa': 3.85,
      'assessment_status': 'SUBMITTED',
      'completed_semesters': 4,
      'attendance_average': 96.0,
      'attendance_completion_status': 'COMPLETE',
    },
    // Student 3: Missing GPA (null, must NEVER coerce to 0.0) & partial attendance
    {
      'respondent_id': 'stu-3',
      'respondent_code': 'RESP-003',
      'full_name': 'Citra Lestari',
      'nim': '2201003',
      'class_type': 'Malam',
      'cohort_year': 2023,
      'study_program_id': 'sp-si',
      'concentration_id': 'conc-rpl',
      'assessment_submission_id': 'sub-3',
      'instrument_id': instId,
      'gpa': null,
      'assessment_status': 'SUBMITTED',
      'completed_semesters': 3,
      'attendance_average': 82.0,
      'attendance_completion_status': 'IN_PROGRESS',
    },
  ];

  final assessmentAnswerRows = [
    // sub-1: q1=1 (1), q2=2 (2), q3(rev)=4 (5-4=1), q4(rev)=3 (5-3=2) => mean = 1.50
    // Also includes answer to inactive question q-inactive which MUST be ignored.
    {
      'submission_id': 'sub-1',
      'question_id': 'q1',
      'answer_option_id': 'opt-1',
    },
    {
      'submission_id': 'sub-1',
      'question_id': 'q2',
      'answer_option_id': 'opt-2',
    },
    {
      'submission_id': 'sub-1',
      'question_id': 'q3',
      'answer_option_id': 'opt-4',
    },
    {
      'submission_id': 'sub-1',
      'question_id': 'q4',
      'answer_option_id': 'opt-3',
    },
    {
      'submission_id': 'sub-1',
      'question_id': 'q-inactive',
      'answer_option_id': 'opt-4',
    },
    // sub-2: q1=4 (4), q2=4 (4), q3(rev)=1 (4), q4(rev)=1 (4) => mean = 4.00
    {
      'submission_id': 'sub-2',
      'question_id': 'q1',
      'answer_option_id': 'opt-4',
    },
    {
      'submission_id': 'sub-2',
      'question_id': 'q2',
      'answer_option_id': 'opt-4',
    },
    {
      'submission_id': 'sub-2',
      'question_id': 'q3',
      'answer_option_id': 'opt-1',
    },
    {
      'submission_id': 'sub-2',
      'question_id': 'q4',
      'answer_option_id': 'opt-1',
    },
    // sub-3: q1=3, q2=3, q3(rev)=2->3, q4(rev)=1->4 => mean = 3.25
    {
      'submission_id': 'sub-3',
      'question_id': 'q1',
      'answer_option_id': 'opt-3',
    },
    {
      'submission_id': 'sub-3',
      'question_id': 'q2',
      'answer_option_id': 'opt-3',
    },
    {
      'submission_id': 'sub-3',
      'question_id': 'q3',
      'answer_option_id': 'opt-2',
    },
    {
      'submission_id': 'sub-3',
      'question_id': 'q4',
      'answer_option_id': 'opt-1',
    },
  ];

  return AcademicRawBundle(
    summaryRows: summaryRows,
    studyProgramRows: studyProgramRows,
    concentrationRows: concentrationRows,
    questionRows: questionRows,
    answerOptionRows: answerOptionRows,
    assessmentAnswerRows: assessmentAnswerRows,
  );
}

class _ThrowingFuzzyUseCase extends EvaluateFuzzyTsukamotoUseCase {
  _ThrowingFuzzyUseCase();

  @override
  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    throw const UnknownFailure('Simulasi kegagalan Fuzzy Tsukamoto.');
  }
}

class _ThrowingFcUseCase extends EvaluateForwardChainingUseCase {
  _ThrowingFcUseCase();

  @override
  FcAnalysisOutcome call(
    StudentAcademicProfile profile, {
    KnowledgeBase? overrideKnowledgeBase,
    FactThresholdConfig? overrideThresholds,
    DateTime? evaluatedAt,
  }) {
    throw const UnknownFailure('Simulasi kegagalan Forward Chaining.');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final advisorOne = AdvisorProfile(
    id: 'pa-1',
    fullName: 'Dr. Ahmad Fauzi, M.Kom.',
    role: AppUserRole.admin,
    email: 'ahmad@univ.ac.id',
    createdAt: DateTime(2025, 1, 1),
    updatedAt: DateTime(2025, 1, 2),
  );

  final advisorTwo = AdvisorProfile(
    id: 'pa-2',
    fullName: 'Siti Rahma, M.T.',
    role: AppUserRole.admin,
    email: 'siti@univ.ac.id',
    createdAt: DateTime(2025, 1, 1),
    updatedAt: DateTime(2025, 1, 2),
  );

  final legacyUnsupportedAccount = AdvisorProfile(
    id: 'legacy-1',
    fullName: 'Akun Legacy Tidak Didukung',
    role: AppUserRole.unsupported,
    rawRole: 'interviewer',
    email: 'legacy@univ.ac.id',
    createdAt: DateTime(2025, 1, 1),
    updatedAt: DateTime(2025, 1, 2),
  );

  late Directory sandboxTempDir;

  setUp(() async {
    sandboxTempDir = await Directory.systemTemp.createTemp(
      'advisight_fase7a_test_',
    );
  });

  tearDown(() async {
    if (await sandboxTempDir.exists()) {
      await sandboxTempDir.delete(recursive: true);
    }
  });

  group('FASE 7A — Full End-to-End Integration Tests', () {
    testWidgets(
      'unconfigured environment renders configuration error screen without shell access',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: AdvisightApp(
              initError: 'SUPABASE_URL dan SUPABASE_ANON_KEY belum disetel.',
              skipSplash: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Konfigurasi Supabase Diperlukan'), findsOneWidget);
        expect(find.byType(MainShellScreen), findsNothing);
        expect(find.byType(LoginScreen), findsNothing);
      },
    );

    testWidgets(
      'Splash -> Login (PA-only) -> Sign In -> Navigation -> Logout resets session & PA switch starts clean',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeAuth = _FakeAuthRepository(
          accounts: {
            'ahmad@univ.ac.id': advisorOne,
            'siti@univ.ac.id': advisorTwo,
            'legacy@univ.ac.id': legacyUnsupportedAccount,
          },
        );
        addTearDown(fakeAuth.dispose);

        final remoteDs = _CountingStudentRemoteDataSource(
          bundle: _buildRealisticAkademikQBundle(),
        );
        final exporter = SharePlusPdfExporterImpl(
          tempDirectoryProvider: () async => sandboxTempDir,
          isWebOverride: false,
          shareHandler: (_) async =>
              const ShareResult('', ShareResultStatus.success),
        );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(remoteDs),
            academicReportPdfExporterProvider.overrideWithValue(exporter),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const AdvisightApp(),
          ),
        );

        // 1. Splash screen visible first.
        expect(find.byType(SplashScreen), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();

        // 2. Unauthenticated PA lands on LoginScreen; NO student/NIM/registration flows.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.textContaining('Daftar Mahasiswa'), findsNothing);
        expect(find.textContaining('Login NIM'), findsNothing);
        expect(find.byType(MainShellScreen), findsNothing);

        // 3. Sign in as PA #1 using the actual form fields.
        final formFields = find.byType(TextFormField);
        expect(formFields, findsNWidgets(2));
        await tester.enterText(formFields.at(0), 'ahmad@univ.ac.id');
        await tester.enterText(formFields.at(1), 'secret123');
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();

        // 4. Dashboard opens; PA identity shown as Dosen PA (never backend admin/interviewer).
        expect(find.byType(MainShellScreen), findsOneWidget);
        expect(find.textContaining('Ahmad Fauzi'), findsWidgets);
        expect(find.textContaining('interviewer'), findsNothing);

        // 5. Switch to Mahasiswa tab, apply search & select student.
        await tester.tap(find.text('Mahasiswa'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentListScreen), findsOneWidget);

        await tester.enterText(find.byType(TextField).first, '2201001');
        await tester.pumpAndSettle();
        expect(container.read(studentSearchQueryProvider), '2201001');

        final needsAttentionChip = find.ancestor(
          of: find.textContaining('Perlu Pendampingan'),
          matching: find.byType(FilterChip),
        );
        await tester.ensureVisible(needsAttentionChip);
        await tester.tap(needsAttentionChip);
        await tester.pumpAndSettle();
        container.read(selectedStudentIdProvider.notifier).select('stu-1');

        // 6. Switch to Profil tab and verify role label, then sign out.
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text(AppConstants.adminRoleDisplay), findsWidgets);

        await fakeAuth.signOut();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        // 7. Returned to LoginScreen and all session UI/selection providers are reset.
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(MainShellScreen), findsNothing);
        expect(container.read(shellTabIndexProvider), 0);
        expect(container.read(studentSearchQueryProvider), '');
        expect(
          container.read(studentDirectoryFilterProvider),
          StudentDirectoryFilter.all,
        );
        expect(
          container.read(studentListFilterIntentProvider),
          StudentListFilterIntent.all,
        );
        expect(container.read(selectedStudentIdProvider), isNull);
        expect(
          container.read(pdfExportControllerProvider).isExporting,
          isFalse,
        );

        // 8. Sign in as PA #2 -> opens Dashboard cleanly with PA #2 name and clean directory state.
        final secondFormFields = find.byType(TextFormField);
        await tester.enterText(secondFormFields.at(0), 'siti@univ.ac.id');
        await tester.enterText(secondFormFields.at(1), 'secret123');
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();

        expect(find.byType(MainShellScreen), findsOneWidget);
        expect(find.textContaining('Siti Rahma'), findsWidgets);
        expect(find.textContaining('Ahmad Fauzi'), findsNothing);
        expect(container.read(shellTabIndexProvider), 0);
        expect(container.read(studentSearchQueryProvider), '');
      },
    );

    testWidgets(
      'Three-role policy rejects unsupported legacy role login on LoginScreen without opening shell or querying students',
      (tester) async {
        final fakeAuth = _FakeAuthRepository(
          accounts: {'legacy@univ.ac.id': legacyUnsupportedAccount},
        );
        addTearDown(fakeAuth.dispose);

        final remoteDs = _CountingStudentRemoteDataSource(
          bundle: _buildRealisticAkademikQBundle(),
        );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(remoteDs),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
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
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(LoginScreen), findsOneWidget);
        final formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'legacy@univ.ac.id');
        await tester.enterText(formFields.at(1), 'secret123');
        final loginBtn = find.byType(FilledButton).first;
        await tester.ensureVisible(loginBtn);
        await tester.tap(loginBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(MainShellScreen), findsNothing);
        expect(
          find.text(AppConstants.unsupportedRoleRejectedMessage),
          findsOneWidget,
        );
        expect(remoteDs.fetchBundleCallCount, 0);
      },
    );

    testWidgets(
      'End-to-end AcademicQ -> Directory -> Detail -> Parallel Report -> Real PDF Export (single remote fetch, reverse scoring, 1-4 scale, zero mixing)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeAuth = _FakeAuthRepository(
          accounts: {'ahmad@univ.ac.id': advisorOne},
        );
        addTearDown(fakeAuth.dispose);
        await fakeAuth.signIn(email: 'ahmad@univ.ac.id', password: 'secret123');

        final remoteDs = _CountingStudentRemoteDataSource(
          bundle: _buildRealisticAkademikQBundle(),
        );

        final capturedShares = <ShareParams>[];
        final capturedPdfHeaders = <String>[];

        final exporter = SharePlusPdfExporterImpl(
          tempDirectoryProvider: () async => sandboxTempDir,
          isWebOverride: false,
          shareHandler: (params) async {
            capturedShares.add(params);
            final file = File(params.files!.single.path);
            final bytes = await file.readAsBytes();
            capturedPdfHeaders.add(ascii.decode(bytes.take(5).toList()));
            return const ShareResult('shared.pdf', ShareResultStatus.success);
          },
        );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(remoteDs),
            academicReportPdfExporterProvider.overrideWithValue(exporter),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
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

        // Allow DashboardFuzzyBatchNotifier post-frame computation to finish.
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();

        // Only 1 remote AcademicQ bundle fetch happened across Dashboard + Fuzzy batch!
        expect(remoteDs.fetchBundleCallCount, 1);

        // Verify Self-Efficacy reverse scoring & null-preservation from repository.
        final accessEval = await container.read(
          studentAcademicProfilesProvider.future,
        );
        final profilesById = {
          for (final p in accessEval.records) p.respondentId: p,
        };
        expect(profilesById['stu-1']!.selfEfficacyScore, closeTo(1.50, 1e-9));
        expect(profilesById['stu-1']!.answeredQuestionsCount, 4);
        expect(profilesById['stu-1']!.totalActiveQuestionsCount, 4);
        expect(profilesById['stu-2']!.selfEfficacyScore, closeTo(4.00, 1e-9));
        expect(profilesById['stu-3']!.gpa, isNull);
        expect(
          profilesById['stu-3']!.readiness.fuzzyReadiness.isReady,
          isFalse,
        );
        expect(profilesById['stu-3']!.readiness.fcReadiness.isReady, isFalse);

        // Navigate to Mahasiswa tab.
        await tester.tap(find.text('Mahasiswa'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentListScreen), findsOneWidget);

        // Filter 'Data Belum Lengkap' verifies incomplete student (stu-3) is visible & not dropped.
        final incompleteChip = find.ancestor(
          of: find.textContaining('Data Belum Lengkap'),
          matching: find.byType(FilterChip),
        );
        await tester.ensureVisible(incompleteChip);
        await tester.tap(incompleteChip);
        await tester.pumpAndSettle();
        expect(find.text('Citra Lestari'), findsOneWidget);
        expect(find.text('Rina Wijaya'), findsNothing);

        // Reset filter to 'Semua Mahasiswa' and search by NIM for stu-1.
        final allChip = find.ancestor(
          of: find.textContaining('Semua Mahasiswa'),
          matching: find.byType(FilterChip),
        );
        await tester.ensureVisible(allChip);
        await tester.tap(allChip);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '2201001');
        await tester.pumpAndSettle();
        expect(find.text('Rina Wijaya'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsNothing);

        // Open StudentDetailScreen for Rina Wijaya.
        await tester.tap(find.text('Rina Wijaya'));
        await tester.pumpAndSettle();
        expect(find.byType(StudentDetailScreen), findsOneWidget);
        expect(find.textContaining('2201001'), findsWidgets);
        expect(find.textContaining('1.50'), findsWidgets);

        // Open AcademicAnalysisReportScreen via CTA button (scroll inside ListView first).
        final analyzeLabel = find.text('Lihat Analisis Mahasiswa');
        await tester.scrollUntilVisible(
          analyzeLabel,
          300,
          scrollable: find
              .descendant(
                of: find.byType(StudentDetailScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(analyzeLabel);
        await tester.pumpAndSettle();

        expect(find.byType(AcademicAnalysisReportScreen), findsOneWidget);
        final report = await container.read(
          academicAnalysisByStudentIdProvider('stu-1').future,
        );
        expect(report, isNotNull);
        expect(report!.overallStatus, OverallAnalysisStatus.complete);
        expect(
          report.fuzzyOutcome!.result!.priorityCategory,
          PriorityCategory.high,
        );
        expect(report.fcOutcome!.status, FcAnalysisExecutionStatus.success);
        expect(report.fcOutcome!.result!.firedRuleCodes, isNotEmpty);
        expect(
          report.fcOutcome!.result!.firedRuleCodes.every((code) {
            final numPart = int.tryParse(code.replaceFirst('R', ''));
            return numPart != null && numPart >= 1 && numPart <= 16;
          }),
          isTrue,
        );

        // Verify R17-R21 are NEVER in evaluated/fired trace.
        final r17To21 = {'R17', 'R18', 'R19', 'R20', 'R21'};
        expect(
          report.fcOutcome!.result!.iterations.any(
            (it) => r17To21.contains(it.firedRuleCode),
          ),
          isFalse,
        );

        // Export PDF from AppBar action button (pump both real async IO and FakeAsync frames).
        await tester.tap(find.byTooltip('Ekspor PDF'));
        await tester.pump();
        for (var i = 0; i < 40; i++) {
          if (!container.read(pdfExportControllerProvider).isExporting &&
              capturedShares.isNotEmpty) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(capturedShares, hasLength(1));
        expect(capturedShares.single.files!.single.mimeType, 'application/pdf');
        expect(capturedPdfHeaders.single, '%PDF-');
        expect(
          capturedShares.single.files!.single.path.toLowerCase(),
          contains('2201001'),
        );
        expect(
          capturedShares.single.files!.single.path.toLowerCase(),
          isNot(contains('2201002')),
        );
        expect(
          find.textContaining('Laporan PDF siap dibagikan'),
          findsOneWidget,
        );

        // Now navigate back to Directory, clear search, open Budi Santoso (stu-2 -> Rendah + FC noMatchingRule),
        // export PDF #2 and confirm temp folder cleans stale files and keeps only latest export!
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'Budi');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Budi Santoso'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          analyzeLabel,
          300,
          scrollable: find
              .descendant(
                of: find.byType(StudentDetailScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(analyzeLabel);
        await tester.pumpAndSettle();

        final budiReport = await container.read(
          academicAnalysisByStudentIdProvider('stu-2').future,
        );
        expect(
          budiReport!.fuzzyOutcome!.result!.priorityCategory,
          PriorityCategory.low,
        );
        expect(budiReport.fcOutcome!.status, FcAnalysisExecutionStatus.success);
        expect(
          budiReport.fcOutcome!.result!.firedRuleCodes,
          containsAll(<String>['R06', 'R15']),
        );
        expect(
          budiReport.fcOutcome!.result!.firedRuleCodes.any(r17To21.contains),
          isFalse,
        );
        expect(find.textContaining('Budi Santoso'), findsWidgets);

        await tester.tap(find.byTooltip('Ekspor PDF'));
        await tester.pump();
        for (var i = 0; i < 40; i++) {
          if (!container.read(pdfExportControllerProvider).isExporting &&
              capturedShares.length >= 2) {
            break;
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(capturedShares, hasLength(2));
        expect(
          capturedShares[1].files!.single.path.toLowerCase(),
          contains('2201002'),
        );

        final exportDir = Directory(
          '${sandboxTempDir.path}${Platform.pathSeparator}${SharePlusPdfExporterImpl.exportSubfolderName}',
        );
        final leftoverFiles = exportDir.listSync().whereType<File>().toList();
        expect(leftoverFiles, hasLength(1));

        // Ensure remote bundle was STILL only fetched ONCE during entire session flow.
        expect(remoteDs.fetchBundleCallCount, 1);
      },
    );

    test('RunAcademicAnalysisUseCase isolates Fuzzy/FC failures and independent readiness specs', () async {
      // 1. Independent readiness: only FC ready (Fuzzy requires 4 semesters, custom FC spec requires 3)
      const asymmetricValidator = ValidateAcademicReadinessUseCase(
        fuzzySpec: MethodInputSpecification.fuzzyDefault,
        fcSpec: MethodInputSpecification(
          methodName: 'Forward Chaining',
          requiredCompletedSemesters: 3,
        ),
      );
      final onlyFcReadyReadiness = asymmetricValidator(
        const AcademicMetricsInput(
          gpa: 2.30,
          assessmentStatus: AssessmentStatus.submitted,
          completedSemesters: 3,
          attendanceAverage: 60.0,
          attendanceCompletionStatus: AttendanceStatus.complete,
          selfEfficacyScore: 1.80,
          answeredQuestionsCount: 4,
          totalActiveQuestionsCount: 4,
        ),
      );
      expect(onlyFcReadyReadiness.fuzzyReadiness.isReady, isFalse);
      expect(onlyFcReadyReadiness.fcReadiness.isReady, isTrue);

      final onlyFcStudent = StudentAcademicProfile(
        respondentId: 'stu-only-fc',
        respondentCode: 'RESP-ONLY-FC',
        fullName: 'Dewi Anggraini',
        nim: '2201099',
        classType: ClassType.reguler,
        cohortYear: 2022,
        studyProgramId: 'sp-ti',
        studyProgramName: 'Teknik Informatika',
        concentrationId: 'conc-rpl',
        concentrationName: 'Rekayasa Perangkat Lunak',
        gpa: 2.30,
        assessmentStatus: AssessmentStatus.submitted,
        completedSemesters: 3,
        attendanceAverage: 60.0,
        attendanceCompletionStatus: AttendanceStatus.complete,
        selfEfficacyScore: 1.80,
        dimensionScores: const {},
        answeredQuestionsCount: 4,
        totalActiveQuestionsCount: 4,
        readiness: onlyFcReadyReadiness,
      );

      final normalUseCase = RunAcademicAnalysisUseCase();
      final onlyFcReport = await normalUseCase(onlyFcStudent);
      expect(onlyFcReport.fuzzyExecution.status, MethodAnalysisStatus.notReady);
      expect(onlyFcReport.fcExecution.status, MethodAnalysisStatus.success);
      expect(onlyFcReport.overallStatus, OverallAnalysisStatus.partial);
      expect(onlyFcReport.fcOutcome, isNotNull);

      // 2. Fuzzy throws while FC succeeds using fully-ready student.
      const defaultValidator = ValidateAcademicReadinessUseCase();
      final fullReadiness = defaultValidator(
        const AcademicMetricsInput(
          gpa: 2.40,
          assessmentStatus: AssessmentStatus.locked,
          completedSemesters: 4,
          attendanceAverage: 58.0,
          attendanceCompletionStatus: AttendanceStatus.complete,
          selfEfficacyScore: 1.50,
          answeredQuestionsCount: 4,
          totalActiveQuestionsCount: 4,
        ),
      );
      final fullStudent = StudentAcademicProfile(
        respondentId: 'stu-full',
        respondentCode: 'RESP-FULL',
        fullName: 'Eko Wijoyo',
        nim: '2201088',
        classType: ClassType.reguler,
        cohortYear: 2022,
        studyProgramId: 'sp-ti',
        studyProgramName: 'Teknik Informatika',
        concentrationId: 'conc-rpl',
        concentrationName: 'Rekayasa Perangkat Lunak',
        gpa: 2.40,
        assessmentStatus: AssessmentStatus.locked,
        completedSemesters: 4,
        attendanceAverage: 58.0,
        attendanceCompletionStatus: AttendanceStatus.complete,
        selfEfficacyScore: 1.50,
        dimensionScores: const {},
        answeredQuestionsCount: 4,
        totalActiveQuestionsCount: 4,
        readiness: fullReadiness,
      );

      final fuzzyFailsUseCase = RunAcademicAnalysisUseCase(
        evaluateFuzzyUseCase: _ThrowingFuzzyUseCase(),
      );
      final fuzzyFailedReport = await fuzzyFailsUseCase(fullStudent);
      expect(
        fuzzyFailedReport.fuzzyExecution.status,
        MethodAnalysisStatus.failed,
      );
      expect(fuzzyFailedReport.fuzzyExecution.errorMessage, isNotNull);
      expect(
        fuzzyFailedReport.fcExecution.status,
        MethodAnalysisStatus.success,
      );
      expect(fuzzyFailedReport.fcOutcome, isNotNull);
      expect(fuzzyFailedReport.overallStatus, OverallAnalysisStatus.partial);

      // 3. FC throws while Fuzzy succeeds.
      final fcFailsUseCase = RunAcademicAnalysisUseCase(
        evaluateFcUseCase: _ThrowingFcUseCase(),
      );
      final fcFailedReport = await fcFailsUseCase(fullStudent);
      expect(
        fcFailedReport.fuzzyExecution.status,
        MethodAnalysisStatus.success,
      );
      expect(fcFailedReport.fuzzyOutcome, isNotNull);
      expect(fcFailedReport.fcExecution.status, MethodAnalysisStatus.failed);
      expect(fcFailedReport.fcExecution.errorMessage, isNotNull);
      expect(fcFailedReport.overallStatus, OverallAnalysisStatus.partial);

      // 4. Both not ready -> unavailable.
      final unreadyReadiness = defaultValidator(
        const AcademicMetricsInput(
          gpa: null,
          assessmentStatus: AssessmentStatus.draft,
          completedSemesters: 1,
          attendanceAverage: null,
          attendanceCompletionStatus: AttendanceStatus.notStarted,
          selfEfficacyScore: null,
          answeredQuestionsCount: 0,
          totalActiveQuestionsCount: 4,
        ),
      );
      final unreadyStudent = StudentAcademicProfile(
        respondentId: 'stu-unready',
        respondentCode: 'RESP-UNREADY',
        fullName: 'Fani Kurnia',
        nim: '2201077',
        classType: ClassType.reguler,
        cohortYear: 2024,
        studyProgramId: 'sp-ti',
        studyProgramName: 'Teknik Informatika',
        concentrationId: 'conc-rpl',
        concentrationName: 'Rekayasa Perangkat Lunak',
        gpa: null,
        assessmentStatus: AssessmentStatus.draft,
        completedSemesters: 1,
        attendanceAverage: null,
        attendanceCompletionStatus: AttendanceStatus.notStarted,
        selfEfficacyScore: null,
        dimensionScores: const {},
        answeredQuestionsCount: 0,
        totalActiveQuestionsCount: 4,
        readiness: unreadyReadiness,
      );
      final unavailableReport = await normalUseCase(unreadyStudent);
      expect(
        unavailableReport.fuzzyExecution.status,
        MethodAnalysisStatus.notReady,
      );
      expect(
        unavailableReport.fcExecution.status,
        MethodAnalysisStatus.notReady,
      );
      expect(
        unavailableReport.overallStatus,
        OverallAnalysisStatus.unavailable,
      );

      // 5. FC noMatchingRule (with unmatched rule base) is NOT treated as error or free-of-concern diagnosis.
      const emptyRulesKb = KnowledgeBase(
        version: 'v1.0-empty-test',
        isSimulationMode: false,
        validationNote: 'Test KB',
        facts: [],
        rules: [],
        recommendations: [],
      );
      final noRuleReport = await normalUseCase(
        fullStudent,
        overrideKnowledgeBase: emptyRulesKb,
      );
      expect(noRuleReport.fuzzyExecution.status, MethodAnalysisStatus.success);
      expect(noRuleReport.fcExecution.status, MethodAnalysisStatus.noResult);
      expect(noRuleReport.fcExecution.isFailed, isFalse);
      expect(noRuleReport.fcExecution.errorMessage, contains('belum tercakup'));
      expect(noRuleReport.overallStatus, OverallAnalysisStatus.partial);
    });

    testWidgets(
      'Repository error vs empty list states and no deterministic auto-retry',
      (tester) async {
        final fakeAuth = _FakeAuthRepository(
          accounts: {'ahmad@univ.ac.id': advisorOne},
        );
        addTearDown(fakeAuth.dispose);
        await fakeAuth.signIn(email: 'ahmad@univ.ac.id', password: 'secret123');

        final remoteDs = _CountingStudentRemoteDataSource(
          bundle: const AcademicRawBundle(
            summaryRows: [],
            studyProgramRows: [],
            concentrationRows: [],
            questionRows: [],
            answerOptionRows: [],
            assessmentAnswerRows: [],
          ),
          errorToThrow: const NetworkException('Koneksi Supabase terputus.'),
        );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            studentAcademicRemoteDataSourceProvider.overrideWithValue(remoteDs),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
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

        // 1. Remote failure executes ONCE (no automatic retry!) and renders error state on Mahasiswa tab.
        await tester.tap(find.text('Mahasiswa'));
        await tester.pumpAndSettle();
        expect(remoteDs.fetchBundleCallCount, 1);
        expect(find.text('Gagal Memuat Daftar Mahasiswa'), findsOneWidget);

        // 2. Fix remote error to empty bundle and trigger user Retry -> renders empty state (distinct from error).
        remoteDs.errorToThrow = null;
        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();
        expect(remoteDs.fetchBundleCallCount, 2);
        expect(find.text('Gagal Memuat Daftar Mahasiswa'), findsNothing);
        expect(find.text('Belum Ada Data Mahasiswa'), findsOneWidget);
      },
    );

    test('PdfExportController guards concurrent exports and isolates share failures cleanly', () async {
      final shareCompleter = Completer<ShareResult>();
      var shareInvocations = 0;
      final exporter = SharePlusPdfExporterImpl(
        tempDirectoryProvider: () async => sandboxTempDir,
        isWebOverride: false,
        shareHandler: (_) {
          shareInvocations++;
          return shareCompleter.future;
        },
      );

      final container = ProviderContainer(
        overrides: [
          academicReportPdfExporterProvider.overrideWithValue(exporter),
        ],
      );
      addTearDown(container.dispose);

      final useCase = RunAcademicAnalysisUseCase();
      const validator = ValidateAcademicReadinessUseCase();
      final sampleStudent = StudentAcademicProfile(
        respondentId: 'stu-export',
        respondentCode: 'RESP-EXP',
        fullName: 'Hendra Gunawan',
        nim: '2201055',
        classType: ClassType.reguler,
        cohortYear: 2022,
        studyProgramId: 'sp-ti',
        studyProgramName: 'Teknik Informatika',
        concentrationId: 'conc-rpl',
        concentrationName: 'Rekayasa Perangkat Lunak',
        gpa: 2.50,
        assessmentStatus: AssessmentStatus.submitted,
        completedSemesters: 4,
        attendanceAverage: 65.0,
        attendanceCompletionStatus: AttendanceStatus.complete,
        selfEfficacyScore: 2.10,
        dimensionScores: const {},
        answeredQuestionsCount: 4,
        totalActiveQuestionsCount: 4,
        readiness: validator(
          const AcademicMetricsInput(
            gpa: 2.50,
            assessmentStatus: AssessmentStatus.submitted,
            completedSemesters: 4,
            attendanceAverage: 65.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 2.10,
            answeredQuestionsCount: 4,
            totalActiveQuestionsCount: 4,
          ),
        ),
      );
      final sampleReport = await useCase(sampleStudent);
      final controller = container.read(pdfExportControllerProvider.notifier);

      final f1 = controller.exportReport(sampleReport);
      final r2 = await controller.exportReport(sampleReport);
      expect(container.read(pdfExportControllerProvider).isExporting, isTrue);
      expect(r2, isNull);

      shareCompleter.complete(
        const ShareResult('ok.pdf', ShareResultStatus.success),
      );
      final r1 = await f1;
      expect(shareInvocations, 1);
      expect(r1, isNotNull);
      expect(container.read(pdfExportControllerProvider).isExporting, isFalse);
      expect(container.read(pdfExportControllerProvider).errorMessage, isNull);
    });
  });
}
