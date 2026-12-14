import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import 'package:advisight/features/forward_chaining/presentation/providers/fc_providers.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const readinessValidator = ValidateAcademicReadinessUseCase();
  final useCase = EvaluateForwardChainingUseCase();

  StudentAcademicProfile buildProfile({
    double? gpa,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int completedSemesters = 4,
    double? attendanceAverage,
    AttendanceStatus attendanceStatus = AttendanceStatus.complete,
    double? selfEfficacyScore,
    int answeredCount = 16,
    int totalActive = 16,
  }) {
    final readiness = readinessValidator(
      AcademicMetricsInput(
        gpa: gpa,
        assessmentStatus: assessmentStatus,
        completedSemesters: completedSemesters,
        attendanceAverage: attendanceAverage,
        attendanceCompletionStatus: attendanceStatus,
        selfEfficacyScore: selfEfficacyScore,
        answeredQuestionsCount: answeredCount,
        totalActiveQuestionsCount: totalActive,
      ),
    );
    return StudentAcademicProfile(
      respondentId: 'r-fc-1',
      respondentCode: 'RESP-FC-001',
      fullName: 'Mahasiswa Uji FC',
      nim: '220099',
      classType: ClassType.reguler,
      cohortYear: 2022,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'c-1',
      concentrationName: 'Sistem Cerdas',
      gpa: gpa,
      assessmentStatus: assessmentStatus,
      completedSemesters: completedSemesters,
      attendanceAverage: attendanceAverage,
      attendanceCompletionStatus: attendanceStatus,
      selfEfficacyScore: selfEfficacyScore,
      answeredQuestionsCount: answeredCount,
      totalActiveQuestionsCount: totalActive,
      readiness: readiness,
    );
  }

  group('EvaluateForwardChainingUseCase', () {
    test('evaluates good, moderate, and problematic profiles end-to-end', () {
      final goodOutcome = useCase(
        buildProfile(
          gpa: 3.80,
          attendanceAverage: 96.0,
          selfEfficacyScore: 3.80,
        ),
      );
      expect(goodOutcome.status, FcAnalysisExecutionStatus.success);
      expect(goodOutcome.isSuccess, isTrue);
      expect(goodOutcome.result!.firedRuleCodes, equals(['R06', 'R15']));
      expect(
        goodOutcome.result!.recommendations.map((r) => r.recommendation.code),
        equals(['REC_PEMELIHARAAN_PRESTASI']),
      );
      expect(goodOutcome.conditionSummary, contains('tinggi'));
      expect(goodOutcome.conditionBullets.length, 3);
      expect(
        goodOutcome.recommendationGuidances['REC_PEMELIHARAAN_PRESTASI'],
        isNotNull,
      );

      final moderateOutcome = useCase(
        buildProfile(
          gpa: 3.00,
          attendanceAverage: 82.0,
          selfEfficacyScore: 2.80,
        ),
      );
      expect(moderateOutcome.status, FcAnalysisExecutionStatus.success);
      expect(moderateOutcome.result!.firedRuleCodes, equals(['R09', 'R16']));

      final poorOutcome = useCase(
        buildProfile(
          gpa: 2.30,
          attendanceAverage: 65.0,
          selfEfficacyScore: 2.10,
        ),
      );
      expect(poorOutcome.status, FcAnalysisExecutionStatus.success);
      expect(
        poorOutcome.result!.firedRuleCodes,
        equals(['R01', 'R05', 'R10', 'R11', 'R14']),
      );
      expect(poorOutcome.recommendationGuidances.length, 4);
    });

    test(
      'rejects incomplete, null, draft, or 0-100 scale data without forcing 0',
      () {
        final missingGpa = buildProfile(
          gpa: null,
          attendanceAverage: 88.0,
          selfEfficacyScore: 3.20,
        );
        final gpaOutcome = useCase(missingGpa);
        expect(gpaOutcome.status, FcAnalysisExecutionStatus.incompleteData);
        expect(gpaOutcome.isSuccess, isFalse);
        expect(gpaOutcome.result, isNull);
        expect(
          gpaOutcome.readiness.completenessStatus,
          DataCompletenessStatus.missingGpa,
        );
        expect(gpaOutcome.errorMessage, contains('IPK'));

        final partialAssessment = buildProfile(
          gpa: 3.10,
          attendanceAverage: 88.0,
          selfEfficacyScore: 2.80,
          answeredCount: 12,
          totalActive: 16,
        );
        final partialOutcome = useCase(partialAssessment);
        expect(partialOutcome.status, FcAnalysisExecutionStatus.incompleteData);
        expect(partialOutcome.result, isNull);
        expect(partialOutcome.readiness.issues, isNotEmpty);

        final normalizedScale100 = buildProfile(
          gpa: 3.20,
          attendanceAverage: 88.0,
          selfEfficacyScore: 78.0,
        );
        final scaleOutcome = useCase(normalizedScale100);
        expect(scaleOutcome.status, FcAnalysisExecutionStatus.incompleteData);
        expect(scaleOutcome.result, isNull);
      },
    );

    test('returns noMatchingRule cleanly when custom KB produces no match', () {
      const emptyKb = KnowledgeBase(
        version: 'empty-test',
        isSimulationMode: true,
        validationNote: 'test',
        facts: [],
        rules: [],
        recommendations: [],
      );
      final outcome = useCase(
        buildProfile(
          gpa: 3.20,
          attendanceAverage: 85.0,
          selfEfficacyScore: 3.00,
        ),
        overrideKnowledgeBase: emptyKb,
      );
      expect(outcome.status, FcAnalysisExecutionStatus.noMatchingRule);
      expect(outcome.result!.status, InferenceStatus.noMatchingRule);
      expect(outcome.conditionBullets.length, 3);
      expect(outcome.errorMessage, contains('empty-test'));
    });

    test('fcAnalysisForStudentProvider evaluates accurately via Riverpod', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = buildProfile(
        gpa: 2.40,
        attendanceAverage: 85.0,
        selfEfficacyScore: 2.10,
      );

      final outcome = container.read(fcAnalysisForStudentProvider(profile));
      expect(outcome.status, FcAnalysisExecutionStatus.success);
      expect(
        outcome.result!.firedRuleCodes,
        equals(['R02', 'R05', 'R12', 'R14']),
      );
      expect(
        outcome.result!.recommendations.map((r) => r.recommendation.code),
        equals([
          'REC_EVALUASI_AKADEMIK',
          'REC_STRATEGI_BELAJAR',
          'REC_DUKUNGAN_SELF_EFFICACY',
        ]),
      );
    });
  });
}
