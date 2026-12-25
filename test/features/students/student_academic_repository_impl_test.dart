import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/students/data/datasources/student_academic_remote_datasource.dart';
import 'package:advisight/features/students/data/policies/student_access_policy_impl.dart';
import 'package:advisight/features/students/data/repositories/student_academic_repository_impl.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/instrument_reference.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRemoteDataSource implements StudentAcademicRemoteDataSource {
  _FakeRemoteDataSource({this.bundle, this.instrument});

  final AcademicRawBundle? bundle;
  final InstrumentReference? instrument;
  int fetchBundleCallCount = 0;

  @override
  Future<AcademicRawBundle> fetchAcademicRawBundle() async {
    fetchBundleCallCount++;
    return bundle!;
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async {
    return instrument;
  }
}

void main() {
  final advisor = AdvisorProfile(
    id: 'advisor-1',
    fullName: 'Dr. Anisa Rahmawati',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final pendingPa = AdvisorProfile(
    id: 'pa-pending',
    fullName: 'Calon PA Pending',
    role: AppUserRole.advisor,
    approvalStatus: AdvisorApprovalStatus.pending,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final unsupportedAccount = AdvisorProfile(
    id: 'legacy-1',
    fullName: 'Akun Legacy',
    role: AppUserRole.unsupported,
    rawRole: 'interviewer',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final sampleBundle = AcademicRawBundle(
    summaryRows: [
      {
        'respondent_id': 'r-2',
        'respondent_code': 'RESP-002',
        'full_name': 'Zaki Pratama',
        'nim': '220002',
        'class_type': 'Malam',
        'cohort_year': 2022,
        'study_program_id': 'sp-unknown',
        'concentration_id': 'conc-unknown',
        'assessment_submission_id': 'sub-2',
        'instrument_id': 'inst-1',
        'gpa': 2.60,
        'assessment_status': 'SUBMITTED',
        'completed_semesters': 2,
        'attendance_average': null,
        'attendance_completion_status': 'IN_PROGRESS',
      },
      {
        'respondent_id': 'r-1',
        'respondent_code': 'RESP-001',
        'full_name': 'Aulia Putri',
        'nim': '220001',
        'class_type': 'Reguler',
        'cohort_year': 2022,
        'study_program_id': 'sp-1',
        'concentration_id': 'conc-1',
        'assessment_submission_id': 'sub-1',
        'instrument_id': 'inst-1',
        'gpa': 3.65,
        'assessment_status': 'LOCKED',
        'completed_semesters': 4,
        'attendance_average': 92.5,
        'attendance_completion_status': 'COMPLETE',
      },
      {
        'respondent_id': 'r-3',
        'respondent_code': 'RESP-003',
        'full_name': 'Bima Saputra',
        'nim': '220003',
        'class_type': 'Shift',
        'cohort_year': 2023,
        'study_program_id': 'sp-1',
        'concentration_id': 'conc-1',
        'assessment_submission_id': null,
        'instrument_id': null,
        'gpa': null,
        'assessment_status': null,
        'completed_semesters': 0,
        'attendance_average': null,
        'attendance_completion_status': 'NOT_STARTED',
      },
    ],
    studyProgramRows: const [
      {'id': 'sp-1', 'name': 'Teknik Informatika'},
    ],
    concentrationRows: const [
      {'id': 'conc-1', 'name': 'Sistem Cerdas'},
    ],
    questionRows: const [
      {
        'id': 'q1',
        'instrument_id': 'inst-1',
        'dimension': 'D1',
        'is_reverse_scored': false,
        'is_active': true,
      },
      {
        'id': 'q2',
        'instrument_id': 'inst-1',
        'dimension': 'D1',
        'is_reverse_scored': true,
        'is_active': true,
      },
      {
        'id': 'q3',
        'instrument_id': 'inst-1',
        'dimension': 'D2',
        'is_reverse_scored': false,
        'is_active': true,
      },
      {
        'id': 'q4-inactive',
        'instrument_id': 'inst-1',
        'dimension': 'D2',
        'is_reverse_scored': false,
        'is_active': false,
      },
    ],
    answerOptionRows: const [
      {'id': 'o1', 'instrument_id': 'inst-1', 'score_value': 1.0},
      {'id': 'o2', 'instrument_id': 'inst-1', 'score_value': 2.0},
      {'id': 'o3', 'instrument_id': 'inst-1', 'score_value': 3.0},
      {'id': 'o4', 'instrument_id': 'inst-1', 'score_value': 4.0},
    ],
    assessmentAnswerRows: const [
      // Complete 3/3 answers for sub-1: 4 + (5-1=4) + 3 = 11/3 = 3.6667
      {'submission_id': 'sub-1', 'question_id': 'q1', 'answer_option_id': 'o4'},
      {'submission_id': 'sub-1', 'question_id': 'q2', 'answer_option_id': 'o1'},
      {'submission_id': 'sub-1', 'question_id': 'q3', 'answer_option_id': 'o3'},
      // Partial 2/3 answers for sub-2: 2 + (5-3=2) = 2.00
      {'submission_id': 'sub-2', 'question_id': 'q1', 'answer_option_id': 'o2'},
      {'submission_id': 'sub-2', 'question_id': 'q2', 'answer_option_id': 'o3'},
    ],
  );

  group('StudentAcademicRepositoryImpl', () {
    test(
      'maps complete, partial, and null students accurately on 1-4 SE scale',
      () async {
        final remote = _FakeRemoteDataSource(bundle: sampleBundle);
        final repo = StudentAcademicRepositoryImpl(
          remoteDataSource: remote,
          accessPolicy: const RoleBasedStudentAccessPolicy(
            AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
        );

        final eval = await repo.fetchAcademicProfiles(advisor: advisor);

        expect(remote.fetchBundleCallCount, 1);
        expect(eval.isAdvisorScoped, isFalse);
        expect(eval.accessMode, StudentAccessMode.adminFull);
        expect(eval.records.length, 3);

        // Sorted alphabetically: Aulia, Bima, Zaki
        final aulia = eval.records[0];
        expect(aulia.fullName, 'Aulia Putri');
        expect(aulia.studyProgramName, 'Teknik Informatika');
        expect(aulia.concentrationName, 'Sistem Cerdas');
        expect(aulia.gpa, 3.65);
        expect(aulia.attendanceAverage, 92.5);
        expect(aulia.selfEfficacyScore, closeTo(11.0 / 3.0, 1e-9));
        expect(aulia.answeredQuestionsCount, 3);
        expect(aulia.totalActiveQuestionsCount, 3);
        expect(aulia.isFuzzyReady, isTrue);
        expect(aulia.isFcReady, isTrue);

        final bima = eval.records[1];
        expect(bima.fullName, 'Bima Saputra');
        expect(bima.gpa, isNull);
        expect(bima.attendanceAverage, isNull);
        expect(bima.selfEfficacyScore, isNull);
        expect(bima.isFuzzyReady, isFalse);
        expect(bima.isFcReady, isFalse);
        expect(
          bima.readiness.overallStatus,
          DataCompletenessStatus.incompleteMultiple,
        );

        final zaki = eval.records[2];
        expect(zaki.fullName, 'Zaki Pratama');
        expect(zaki.studyProgramName, '-');
        expect(zaki.concentrationName, '-');
        expect(zaki.attendanceAverage, isNull); // never coerced to 0!
        expect(zaki.selfEfficacyScore, closeTo(2.0, 1e-9));
        expect(zaki.answeredQuestionsCount, 2);
        expect(zaki.totalActiveQuestionsCount, 3);
        expect(zaki.isFuzzyReady, isFalse);
        expect(zaki.isFcReady, isFalse);
      },
    );

    test(
      'fails closed before querying remote datasource for pending PA',
      () async {
        final remote = _FakeRemoteDataSource(bundle: sampleBundle);
        final repo = StudentAcademicRepositoryImpl(
          remoteDataSource: remote,
          accessPolicy: const RoleBasedStudentAccessPolicy(
            AppEnvironmentConfig(environment: AppEnvironment.production),
          ),
        );

        await expectLater(
          () => repo.fetchAcademicProfiles(advisor: pendingPa),
          throwsA(
            isA<AuthorizationFailure>().having(
              (f) => f.code,
              'code',
              AppConstants.advisorPendingApprovalCode,
            ),
          ),
        );
        expect(remote.fetchBundleCallCount, 0);
      },
    );

    test(
      'rejects unsupported legacy roles before querying remote datasource',
      () async {
        final remote = _FakeRemoteDataSource(bundle: sampleBundle);
        final repo = StudentAcademicRepositoryImpl(
          remoteDataSource: remote,
          accessPolicy: const RoleBasedStudentAccessPolicy(
            AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
        );

        await expectLater(
          () => repo.fetchAcademicProfiles(advisor: unsupportedAccount),
          throwsA(
            isA<AuthorizationFailure>().having(
              (f) => f.code,
              'code',
              AppConstants.unsupportedRoleForbiddenCode,
            ),
          ),
        );
        expect(remote.fetchBundleCallCount, 0);
      },
    );

    test('fetches active instrument reference cleanly', () async {
      const refInstrument = InstrumentReference(
        name: 'Kuesioner Self-Assessment Akademik Mahasiswa (Adaptasi TIASS)',
        version: '1.0',
        scaleType: 'Likert',
        scaleCount: 4,
        options: [
          InstrumentOptionRef(
            label: 'STS (Sangat Tidak Sesuai)',
            scoreValue: 1.0,
            order: 1,
          ),
        ],
        questions: [
          InstrumentQuestionRef(
            code: 'D1-01',
            text: 'Pertanyaan contoh',
            dimension: 'Interaksi Lingkungan Kampus',
            order: 1,
            isReverseScored: false,
          ),
        ],
      );
      final remote = _FakeRemoteDataSource(instrument: refInstrument);
      final repo = StudentAcademicRepositoryImpl(
        remoteDataSource: remote,
        accessPolicy: const RoleBasedStudentAccessPolicy(
          AppEnvironmentConfig(environment: AppEnvironment.development),
        ),
      );

      final result = await repo.fetchActiveInstrumentReference();
      expect(result, isNotNull);
      expect(result!.name, contains('TIASS'));
      expect(result.options.length, 1);
      expect(result.questions.length, 1);
    });

    test(
      'parses string-serialized numeric fields, preserves leading-zero NIM, keeps nulls as null, and deduplicates respondent rows',
      () async {
        final duplicateAndStringBundle = AcademicRawBundle(
          summaryRows: [
            {
              'respondent_id': 'r-lz',
              'respondent_code': 'RSP-2026-01',
              'full_name': 'Siti Leading Zero',
              'nim': '012416001',
              'class_type': 'Reguler',
              'cohort_year': '2024',
              'study_program_id': 'sp-1',
              'concentration_id': 'conc-1',
              'assessment_submission_id': null,
              'instrument_id': null,
              'gpa': '3.37',
              'assessment_status': null,
              'completed_semesters': '4',
              'attendance_average': '96.5333333333333333',
              'attendance_completion_status': 'COMPLETE',
            },
            {
              'respondent_id': 'r-lz',
              'respondent_code': 'RSP-2026-01',
              'full_name': 'Siti Leading Zero Duplikat',
              'nim': '012416001',
              'class_type': 'Reguler',
              'cohort_year': 2024,
              'study_program_id': 'sp-1',
              'concentration_id': 'conc-1',
              'assessment_submission_id': null,
              'instrument_id': null,
              'gpa': null,
              'assessment_status': null,
              'completed_semesters': 0,
              'attendance_average': '',
              'attendance_completion_status': 'NOT_STARTED',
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

        final remote = _FakeRemoteDataSource(bundle: duplicateAndStringBundle);
        final repo = StudentAcademicRepositoryImpl(
          remoteDataSource: remote,
          accessPolicy: const RoleBasedStudentAccessPolicy(
            AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
        );

        final eval = await repo.fetchAcademicProfiles(advisor: advisor);
        expect(eval.records.length, 1);
        final student = eval.records.first;
        expect(student.nim, '012416001');
        expect(student.cohortYear, 2024);
        expect(student.completedSemesters, 4);
        expect(student.gpa, closeTo(3.37, 1e-9));
        expect(student.attendanceAverage, closeTo(96.5333333333, 1e-6));
        expect(student.selfEfficacyScore, isNull);
      },
    );
  });
}
