import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const validator = ValidateAcademicReadinessUseCase();

  group('ValidateAcademicReadinessUseCase', () {
    test('marks complete valid academic data ready for both methods', () {
      final result = validator(
        const AcademicMetricsInput(
          gpa: 3.45,
          assessmentStatus: AssessmentStatus.locked,
          completedSemesters: 4,
          attendanceAverage: 88.5,
          attendanceCompletionStatus: AttendanceStatus.complete,
          selfEfficacyScore: 3.12,
          answeredQuestionsCount: 16,
          totalActiveQuestionsCount: 16,
        ),
      );

      expect(result.isBothReady, isTrue);
      expect(result.fuzzyReadiness.isReady, isTrue);
      expect(result.fcReadiness.isReady, isTrue);
      expect(result.overallStatus, DataCompletenessStatus.complete);
      expect(result.overallLabel, 'Data Lengkap');
    });

    test(
      'rejects partial questionnaire answers even if descriptive score exists',
      () {
        final result = validator(
          const AcademicMetricsInput(
            gpa: 3.10,
            assessmentStatus: AssessmentStatus.submitted,
            completedSemesters: 4,
            attendanceAverage: 82.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 3.00,
            answeredQuestionsCount: 12,
            totalActiveQuestionsCount: 16,
          ),
        );

        expect(result.fuzzyReadiness.isReady, isFalse);
        expect(result.fcReadiness.isReady, isFalse);
        expect(
          result.fuzzyReadiness.completenessStatus,
          DataCompletenessStatus.incompleteAssessment,
        );
        expect(result.fuzzyReadiness.issues.first, contains('12/16 item'));
      },
    );

    test(
      'handles null GPA, incomplete attendance, and DRAFT status explicitly',
      () {
        final missingGpa = validator(
          const AcademicMetricsInput(
            gpa: null,
            assessmentStatus: AssessmentStatus.locked,
            completedSemesters: 4,
            attendanceAverage: 85.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 2.80,
            answeredQuestionsCount: 16,
            totalActiveQuestionsCount: 16,
          ),
        );
        expect(missingGpa.fuzzyReadiness.isReady, isFalse);
        expect(missingGpa.overallStatus, DataCompletenessStatus.missingGpa);

        final waitingAttendance = validator(
          const AcademicMetricsInput(
            gpa: 3.00,
            assessmentStatus: AssessmentStatus.submitted,
            completedSemesters: 2,
            attendanceAverage: null,
            attendanceCompletionStatus: AttendanceStatus.inProgress,
            selfEfficacyScore: 2.80,
            answeredQuestionsCount: 16,
            totalActiveQuestionsCount: 16,
          ),
        );
        expect(waitingAttendance.fuzzyReadiness.isReady, isFalse);
        expect(
          waitingAttendance.overallStatus,
          DataCompletenessStatus.waitingAttendance,
        );

        final multipleMissing = validator(
          const AcademicMetricsInput(
            gpa: null,
            assessmentStatus: AssessmentStatus.draft,
            completedSemesters: 0,
            attendanceAverage: null,
            attendanceCompletionStatus: AttendanceStatus.notStarted,
            selfEfficacyScore: null,
            answeredQuestionsCount: 0,
            totalActiveQuestionsCount: 16,
          ),
        );
        expect(
          multipleMissing.overallStatus,
          DataCompletenessStatus.incompleteMultiple,
        );
        expect(
          multipleMissing.fuzzyReadiness.issues.length,
          greaterThanOrEqualTo(3),
        );
      },
    );

    test(
      'rejects out-of-range and non-finite numeric values (0-100 SE rejected)',
      () {
        final result = validator(
          const AcademicMetricsInput(
            gpa: 4.20,
            assessmentStatus: AssessmentStatus.locked,
            completedSemesters: 4,
            attendanceAverage: 105.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 78.5, // Normalized 0-100 must be rejected!
            answeredQuestionsCount: 16,
            totalActiveQuestionsCount: 16,
          ),
        );

        expect(result.fuzzyReadiness.isReady, isFalse);
        expect(result.fcReadiness.isReady, isFalse);
        expect(result.fuzzyReadiness.issues.length, 3);

        final nanResult = validator(
          const AcademicMetricsInput(
            gpa: double.nan,
            assessmentStatus: AssessmentStatus.locked,
            completedSemesters: 4,
            attendanceAverage: 80.0,
            attendanceCompletionStatus: AttendanceStatus.complete,
            selfEfficacyScore: 3.0,
            answeredQuestionsCount: 16,
            totalActiveQuestionsCount: 16,
          ),
        );
        expect(nanResult.fuzzyReadiness.isReady, isFalse);
        expect(nanResult.fcReadiness.isReady, isFalse);
      },
    );

    test('evaluates fuzzyReadiness and fcReadiness independently', () {
      const independentValidator = ValidateAcademicReadinessUseCase(
        fuzzySpec: MethodInputSpecification(
          methodName: 'Fuzzy Tsukamoto',
          requireAttendance: true,
        ),
        fcSpec: MethodInputSpecification(
          methodName: 'Forward Chaining',
          requireAttendance: false,
        ),
      );

      final result = independentValidator(
        const AcademicMetricsInput(
          gpa: 3.20,
          assessmentStatus: AssessmentStatus.locked,
          completedSemesters: 2,
          attendanceAverage: null,
          attendanceCompletionStatus: AttendanceStatus.inProgress,
          selfEfficacyScore: 3.10,
          answeredQuestionsCount: 16,
          totalActiveQuestionsCount: 16,
        ),
      );

      expect(result.fuzzyReadiness.isReady, isFalse);
      expect(result.fcReadiness.isReady, isTrue);
      expect(result.isPartialReady, isTrue);
      expect(result.isAnyReady, isTrue);
      expect(result.overallLabel, 'Siap Sebagian');
    });
  });
}
