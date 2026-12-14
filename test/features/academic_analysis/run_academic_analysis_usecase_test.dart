import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/academic_analysis/domain/entities/academic_analysis_report.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/forward_chaining/domain/config/fact_threshold_config.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingFuzzyUseCase extends EvaluateFuzzyTsukamotoUseCase {
  @override
  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    throw StateError('Simulated Fuzzy engine crash');
  }
}

class _ThrowingFcUseCase extends EvaluateForwardChainingUseCase {
  @override
  FcAnalysisOutcome call(
    StudentAcademicProfile profile, {
    KnowledgeBase? overrideKnowledgeBase,
    FactThresholdConfig? overrideThresholds,
    DateTime? evaluatedAt,
  }) {
    throw StateError('Simulated Forward Chaining engine crash');
  }
}

class _ErrorOutcomeFuzzyUseCase extends EvaluateFuzzyTsukamotoUseCase {
  @override
  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    return FuzzyAnalysisOutcome.error(
      readiness: profile.readiness.fuzzyReadiness,
      errorMessage: 'Simulated controlled Fuzzy failure',
      evaluatedAt: evaluatedAt,
    );
  }
}

void main() {
  const readinessValidator = ValidateAcademicReadinessUseCase();
  final orchestrator = RunAcademicAnalysisUseCase();

  StudentAcademicProfile buildProfile({
    String respondentId = 'r-orch-1',
    String fullName = 'Andi Pratama',
    String nim = '220101',
    double? gpa,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int completedSemesters = 4,
    double? attendanceAverage,
    AttendanceStatus attendanceStatus = AttendanceStatus.complete,
    double? selfEfficacyScore,
    int answeredCount = 16,
    int totalActive = 16,
    Map<String, double> dimensionScores = const {},
    AcademicReadiness? overrideReadiness,
  }) {
    final readiness =
        overrideReadiness ??
        readinessValidator(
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
      respondentId: respondentId,
      respondentCode: 'RESP-$respondentId',
      fullName: fullName,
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
      attendanceAverage: attendanceAverage,
      attendanceCompletionStatus: attendanceStatus,
      selfEfficacyScore: selfEfficacyScore,
      dimensionScores: dimensionScores,
      answeredQuestionsCount: answeredCount,
      totalActiveQuestionsCount: totalActive,
      readiness: readiness,
    );
  }

  group('RunAcademicAnalysisUseCase — Parallel Inference Architecture', () {
    test(
      'A. executes both Fuzzy and FC independently when data is complete',
      () async {
        final profile = buildProfile(
          gpa: 2.30,
          attendanceAverage: 65.0,
          selfEfficacyScore: 2.10,
        );
        final fixedTime = DateTime(2026, 12, 14, 15, 0);

        final report = await orchestrator(profile, analyzedAt: fixedTime);

        expect(report.analyzedAt, fixedTime);
        expect(report.overallStatus, OverallAnalysisStatus.complete);
        expect(report.student.respondentId, 'r-orch-1');
        expect(report.student.fullName, 'Andi Pratama');
        expect(report.student.nim, '220101');
        expect(report.student.selfEfficacyScore, 2.10);

        // Fuzzy result intact
        expect(report.fuzzyExecution.status, MethodAnalysisStatus.success);
        expect(report.hasFuzzyResult, isTrue);
        expect(
          report.fuzzyOutcome!.result!.priorityCategory,
          PriorityCategory.high,
        );
        expect(report.fuzzyOutcome!.result!.finalScore, closeTo(75.0, 1e-12));

        // FC result intact & free of Fuzzy output injection
        expect(report.fcExecution.status, MethodAnalysisStatus.success);
        expect(report.hasFcResult, isTrue);
        expect(
          report.fcOutcome!.result!.initialFacts,
          equals([
            'IPK_PERLU_PERHATIAN',
            'KEHADIRAN_DI_BAWAH_STANDAR',
            'SE_RENDAH',
          ]),
        );
        expect(
          report.fcOutcome!.result!.firedRuleCodes,
          equals(['R01', 'R05', 'R10', 'R11', 'R14']),
        );
        expect(report.fcOutcome!.result!.recommendations.length, 4);
        expect(
          report.fcOutcome!.result!.finalWorkingMemory.any(
            (f) => f.contains('FUZZY') || f.contains('TSUKAMOTO'),
          ),
          isFalse,
        );

        // Summary separation and non-diagnostic wording
        expect(report.summary.fuzzyPerspective.isAvailable, isTrue);
        expect(report.summary.fcPerspective.isAvailable, isTrue);
        expect(report.summary.fcPerspective.recommendations.length, 4);
        expect(report.summary.fcPerspective.derivedIndications.length, 2);
        expect(
          report.summary.overallConclusion.toLowerCase(),
          isNot(contains('diagnosis')),
        );
        expect(report.summary.advisorDecisionNote, contains('Dosen PA'));
      },
    );

    test('A2. rejects invalid student identity explicitly', () async {
      final invalidIdentity = buildProfile(respondentId: '  ', fullName: '');
      expect(
        () => orchestrator(invalidIdentity),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test(
      'B1. preserves Fuzzy output when only Fuzzy is ready and FC is notReady',
      () async {
        final base = buildProfile(
          gpa: 3.80,
          attendanceAverage: 96.0,
          selfEfficacyScore: 3.80,
        );
        const customFcNotReady = MethodReadiness(
          methodName: 'Forward Chaining',
          isReady: false,
          issues: ['Syarat khusus FC belum terpenuhi (simulasi).'],
          completenessStatus: DataCompletenessStatus.incompleteMultiple,
          summaryMessage: 'Forward Chaining belum siap dijalankan.',
        );
        final asymmetric = buildProfile(
          gpa: 3.80,
          attendanceAverage: 96.0,
          selfEfficacyScore: 3.80,
          overrideReadiness: AcademicReadiness(
            fuzzyReadiness: base.readiness.fuzzyReadiness,
            fcReadiness: customFcNotReady,
            overallStatus: DataCompletenessStatus.incompleteMultiple,
          ),
        );

        final report = await orchestrator(asymmetric);

        expect(report.overallStatus, OverallAnalysisStatus.partial);
        expect(report.fuzzyExecution.status, MethodAnalysisStatus.success);
        expect(report.fuzzyOutcome!.result!.finalScore, closeTo(0.0, 1e-12));
        expect(report.fcExecution.status, MethodAnalysisStatus.notReady);
        expect(report.fcOutcome!.result, isNull);
        expect(report.summary.fuzzyPerspective.isAvailable, isTrue);
        expect(report.summary.fcPerspective.isAvailable, isFalse);
        expect(
          report.summary.fcPerspective.explanation,
          contains('Syarat khusus FC belum terpenuhi'),
        );
        expect(
          report.summary.overallConclusion,
          contains('Forward Chaining belum tersedia'),
        );
      },
    );

    test(
      'B2. preserves FC output when only FC is ready and Fuzzy is notReady',
      () async {
        final base = buildProfile(
          gpa: 3.00,
          attendanceAverage: 85.0,
          selfEfficacyScore: 2.80,
        );
        const customFuzzyNotReady = MethodReadiness(
          methodName: 'Fuzzy Tsukamoto',
          isReady: false,
          issues: ['Syarat khusus Fuzzy belum terpenuhi (simulasi).'],
          completenessStatus: DataCompletenessStatus.incompleteMultiple,
          summaryMessage: 'Fuzzy Tsukamoto belum siap dijalankan.',
        );
        final asymmetric = buildProfile(
          gpa: 3.00,
          attendanceAverage: 85.0,
          selfEfficacyScore: 2.80,
          overrideReadiness: AcademicReadiness(
            fuzzyReadiness: customFuzzyNotReady,
            fcReadiness: base.readiness.fcReadiness,
            overallStatus: DataCompletenessStatus.incompleteMultiple,
          ),
        );

        final report = await orchestrator(asymmetric);

        expect(report.overallStatus, OverallAnalysisStatus.partial);
        expect(report.fuzzyExecution.status, MethodAnalysisStatus.notReady);
        expect(report.fuzzyOutcome!.result, isNull);
        expect(report.fcExecution.status, MethodAnalysisStatus.success);
        expect(
          report.fcOutcome!.result!.firedRuleCodes,
          equals(['R09', 'R16']),
        );
        expect(report.summary.fuzzyPerspective.isAvailable, isFalse);
        expect(report.summary.fcPerspective.isAvailable, isTrue);
        expect(
          report.summary.overallConclusion,
          contains('Fuzzy Tsukamoto belum tersedia'),
        );
      },
    );

    test('B3 & D. marks unavailable when both methods notReady & preserves nulls + 1-4 scale guard', () async {
      final nullProfile = buildProfile(
        gpa: null,
        attendanceAverage: null,
        attendanceStatus: AttendanceStatus.notStarted,
        completedSemesters: 0,
        selfEfficacyScore: null,
        answeredCount: 0,
      );
      final reportNull = await orchestrator(nullProfile);

      expect(reportNull.overallStatus, OverallAnalysisStatus.unavailable);
      expect(reportNull.fuzzyExecution.status, MethodAnalysisStatus.notReady);
      expect(reportNull.fcExecution.status, MethodAnalysisStatus.notReady);
      expect(reportNull.student.gpa, isNull);
      expect(reportNull.student.attendanceAverage, isNull);
      expect(reportNull.student.selfEfficacyScore, isNull);
      expect(reportNull.fuzzyOutcome!.result, isNull);
      expect(reportNull.fcOutcome!.result, isNull);
      expect(
        reportNull.summary.overallConclusion,
        contains('belum ada hasil inferensi yang valid'),
      );

      // Self-Efficacy 0-100 scale (e.g. 78.0) must fail readiness validation
      final scale100Profile = buildProfile(
        gpa: 3.20,
        attendanceAverage: 88.0,
        selfEfficacyScore: 78.0,
      );
      final report100 = await orchestrator(scale100Profile);
      expect(report100.overallStatus, OverallAnalysisStatus.unavailable);
      expect(report100.fuzzyExecution.status, MethodAnalysisStatus.notReady);
      expect(report100.fcExecution.status, MethodAnalysisStatus.notReady);
    });

    test(
      'C1. isolates Fuzzy crash so FC output still succeeds cleanly',
      () async {
        final resilient = RunAcademicAnalysisUseCase(
          evaluateFuzzyUseCase: _ThrowingFuzzyUseCase(),
        );
        final profile = buildProfile(
          gpa: 2.30,
          attendanceAverage: 65.0,
          selfEfficacyScore: 2.10,
        );

        final report = await resilient(profile);

        expect(report.overallStatus, OverallAnalysisStatus.partial);
        expect(report.fuzzyExecution.status, MethodAnalysisStatus.failed);
        expect(report.fuzzyOutcome, isNull);
        expect(report.fuzzyExecution.errorMessage, isNotEmpty);
        expect(report.summary.fuzzyPerspective.isAvailable, isFalse);
        expect(report.summary.fuzzyPerspective.priorityCategory, isNull);

        expect(report.fcExecution.status, MethodAnalysisStatus.success);
        expect(
          report.fcOutcome!.result!.firedRuleCodes,
          equals(['R01', 'R05', 'R10', 'R11', 'R14']),
        );
        expect(report.summary.fcPerspective.isAvailable, isTrue);
        expect(
          report.summary.overallConclusion,
          contains('Fuzzy Tsukamoto gagal diproses'),
        );
      },
    );

    test(
      'C2. isolates FC crash so Fuzzy output still succeeds cleanly',
      () async {
        final resilient = RunAcademicAnalysisUseCase(
          evaluateFcUseCase: _ThrowingFcUseCase(),
        );
        final profile = buildProfile(
          gpa: 3.80,
          attendanceAverage: 96.0,
          selfEfficacyScore: 3.80,
        );

        final report = await resilient(profile);

        expect(report.overallStatus, OverallAnalysisStatus.partial);
        expect(report.fcExecution.status, MethodAnalysisStatus.failed);
        expect(report.fcOutcome, isNull);
        expect(report.summary.fcPerspective.isAvailable, isFalse);
        expect(report.summary.fcPerspective.recommendations, isEmpty);

        expect(report.fuzzyExecution.status, MethodAnalysisStatus.success);
        expect(report.fuzzyOutcome!.result!.finalScore, closeTo(0.0, 1e-12));
        expect(report.summary.fuzzyPerspective.isAvailable, isTrue);
        expect(
          report.summary.overallConclusion,
          contains('Forward Chaining gagal diproses'),
        );
      },
    );

    test('C3. handles double failure gracefully as unavailable without fake labels', () async {
      final allFailing = RunAcademicAnalysisUseCase(
        evaluateFuzzyUseCase: _ErrorOutcomeFuzzyUseCase(),
        evaluateFcUseCase: _ThrowingFcUseCase(),
      );
      final profile = buildProfile(
        gpa: 2.95,
        attendanceAverage: 77.5,
        selfEfficacyScore: 2.75,
      );

      final report = await allFailing(profile);

      expect(report.overallStatus, OverallAnalysisStatus.unavailable);
      expect(report.fuzzyExecution.status, MethodAnalysisStatus.failed);
      expect(report.fcExecution.status, MethodAnalysisStatus.failed);
      expect(report.summary.fuzzyPerspective.finalScore, isNull);
      expect(report.summary.fuzzyPerspective.priorityCategory, isNull);
      expect(report.summary.fcPerspective.recommendations, isEmpty);
      expect(
        report.summary.overallConclusion,
        contains('belum ada hasil inferensi yang valid'),
      );
    });

    test('E. handles FC noMatchingRule without concluding student is in good condition', () async {
      const emptyKb = KnowledgeBase(
        version: 'empty-v1',
        isSimulationMode: true,
        validationNote: 'test',
        facts: [],
        rules: [],
        recommendations: [],
      );
      final profile = buildProfile(
        gpa: 3.20,
        attendanceAverage: 85.0,
        selfEfficacyScore: 3.00,
      );

      final report = await orchestrator(
        profile,
        overrideKnowledgeBase: emptyKb,
      );

      expect(report.overallStatus, OverallAnalysisStatus.partial);
      expect(report.fuzzyExecution.status, MethodAnalysisStatus.success);
      expect(report.fcExecution.status, MethodAnalysisStatus.noResult);
      expect(
        report.summary.fcPerspective.explanation,
        contains('tidak menyimpulkan mahasiswa berada dalam kondisi baik'),
      );
      expect(
        report.summary.overallConclusion,
        contains(
          'tidak dapat disimpulkan bahwa mahasiswa berada dalam kondisi baik',
        ),
      );
    });
  });
}
