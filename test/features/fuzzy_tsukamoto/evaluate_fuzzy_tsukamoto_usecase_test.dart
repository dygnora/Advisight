import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/functions/membership_function.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/fuzzy_tsukamoto/presentation/providers/fuzzy_providers.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const readinessValidator = ValidateAcademicReadinessUseCase();
  final useCase = EvaluateFuzzyTsukamotoUseCase();

  StudentAcademicProfile buildProfile({
    double? gpa,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int completedSemesters = 4,
    double? attendanceAverage,
    AttendanceStatus attendanceStatus = AttendanceStatus.complete,
    double? selfEfficacyScore,
    int answeredCount = 16,
    int totalActive = 16,
    Map<String, double> dimensionScores = const {},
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
      respondentId: 'r-1',
      respondentCode: 'RESP-001',
      fullName: 'Mahasiswa Uji',
      nim: '220001',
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
      dimensionScores: dimensionScores,
      answeredQuestionsCount: answeredCount,
      totalActiveQuestionsCount: totalActive,
      readiness: readiness,
    );
  }

  group('EvaluateFuzzyTsukamotoUseCase', () {
    test('evaluates complete student profiles across good, medium, and poor states', () {
      final goodProfile = buildProfile(
        gpa: 3.90,
        attendanceAverage: 98.0,
        selfEfficacyScore: 3.90,
      );
      final goodOutcome = useCase(goodProfile);
      expect(goodOutcome.status, FuzzyAnalysisExecutionStatus.success);
      expect(goodOutcome.result!.finalScore, closeTo(0.0, 1e-12));
      expect(goodOutcome.result!.priorityCategory, PriorityCategory.low);
      expect(goodOutcome.guidance, isNotNull);

      final mediumProfile = buildProfile(
        gpa: 2.95,
        attendanceAverage: 77.5,
        selfEfficacyScore: 2.75,
      );
      final mediumOutcome = useCase(mediumProfile);
      expect(mediumOutcome.status, FuzzyAnalysisExecutionStatus.success);
      expect(mediumOutcome.result!.priorityCategory, PriorityCategory.high);

      final poorProfile = buildProfile(
        gpa: 1.80,
        attendanceAverage: 52.0,
        selfEfficacyScore: 1.50,
        dimensionScores: const {'Keseimbangan Kuliah & Pribadi': 1.40},
      );
      final poorOutcome = useCase(poorProfile);
      expect(poorOutcome.status, FuzzyAnalysisExecutionStatus.success);
      expect(poorOutcome.result!.finalScore, closeTo(100.0, 1e-12));
      expect(poorOutcome.result!.priorityCategory, PriorityCategory.high);
      expect(
        poorOutcome.guidance!.contributingFactors.any(
          (f) => f.contains('Keseimbangan Kuliah & Pribadi'),
        ),
        isTrue,
      );
    });

    test('returns incompleteData without running engine when data is null or partial', () {
      final nullProfile = buildProfile(
        gpa: null,
        assessmentStatus: null,
        completedSemesters: 0,
        attendanceAverage: null,
        attendanceStatus: AttendanceStatus.notStarted,
        selfEfficacyScore: null,
        answeredCount: 0,
      );

      final outcome = useCase(nullProfile);
      expect(outcome.status, FuzzyAnalysisExecutionStatus.incompleteData);
      expect(outcome.result, isNull);
      expect(outcome.guidance, isNull);
      expect(outcome.readiness.isReady, isFalse);
      expect(outcome.errorMessage, isNotNull);

      final scaled0To100Profile = buildProfile(
        gpa: 3.20,
        attendanceAverage: 85.0,
        selfEfficacyScore: 78.0, // invalid 0-100 scale must NOT be evaluated
      );
      final invalidScaleOutcome = useCase(scaled0To100Profile);
      expect(
        invalidScaleOutcome.status,
        FuzzyAnalysisExecutionStatus.incompleteData,
      );
      expect(invalidScaleOutcome.result, isNull);
    });

    test('returns noActiveRules cleanly when sum(alpha_i) == 0', () {
      final gapConfig = TsukamotoConfig(
        configVersion: 'test-gap',
        isSimulationMode: true,
        validationNote: 'gap',
        gpaSets: const VariableFuzzySets(
          variableName: 'IPK',
          domainLabel: '0–4',
          low: LeftShoulderMF(flatEnd: 1.0, zeroStart: 1.5),
          medium: TriangularMF(left: 2.5, peak: 3.0, right: 3.5),
          high: RightShoulderMF(zeroEnd: 3.5, flatStart: 4.0),
        ),
        attendanceSets: TsukamotoConfig.simulationDraft.attendanceSets,
        selfEfficacySets: TsukamotoConfig.simulationDraft.selfEfficacySets,
        lowPriorityConsequent:
            TsukamotoConfig.simulationDraft.lowPriorityConsequent,
        highPriorityConsequent:
            TsukamotoConfig.simulationDraft.highPriorityConsequent,
        rules: TsukamotoConfig.simulationDraft.rules,
      );

      final profile = buildProfile(
        gpa: 2.0,
        attendanceAverage: 75.0,
        selfEfficacyScore: 2.5,
      );
      final outcome = useCase(profile, overrideConfig: gapConfig);
      expect(outcome.status, FuzzyAnalysisExecutionStatus.noActiveRules);
      expect(outcome.result!.finalScore, isNull);
      expect(outcome.guidance, isNull);
    });

    test('fuzzyAnalysisForStudentProvider evaluates via Riverpod', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = buildProfile(
        gpa: 3.84,
        attendanceAverage: 97.5,
        selfEfficacyScore: 3.13,
      );
      final outcome = container.read(fuzzyAnalysisForStudentProvider(profile));
      expect(outcome.isSuccess, isTrue);
      expect(outcome.result!.finalScore, closeTo(33.0, 1e-9));
      expect(outcome.result!.priorityCategory, PriorityCategory.low);
    });
  });
}
