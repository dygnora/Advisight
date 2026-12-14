import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/services/student_directory_filter_service.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = StudentDirectoryFilterService();
  const validator = ValidateAcademicReadinessUseCase();
  final fuzzyUseCase = EvaluateFuzzyTsukamotoUseCase();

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

  group('StudentDirectoryFilterService', () {
    final highRisk = buildStudent(
      id: 's1',
      name: 'Budi Santoso',
      nim: '220001',
      gpa: 2.30,
      attendance: 65.0,
      selfEfficacy: 2.10,
    );
    final medRisk = buildStudent(
      id: 's2',
      name: 'Citra Lestari',
      nim: '220002',
      gpa: 3.20,
      attendance: 83.0,
      selfEfficacy: 3.05,
    );
    final lowRisk = buildStudent(
      id: 's3',
      name: 'Dewi Permata',
      nim: '220003',
      gpa: 3.85,
      attendance: 96.0,
      selfEfficacy: 3.80,
    );
    final readyUnanalyzed = buildStudent(
      id: 's4',
      name: 'Eka Wijaya',
      nim: '220004',
      gpa: 3.10,
      attendance: 88.0,
      selfEfficacy: 3.10,
    );
    final incompleteMissingGpa = buildStudent(
      id: 's5',
      name: 'Farhan Malik',
      nim: '220005',
      gpa: null,
    );
    final invalidScale100Se = buildStudent(
      id: 's6',
      name: 'Gita Purnama',
      nim: '220006',
      gpa: 3.40,
      attendance: 90.0,
      selfEfficacy: 75.0,
    );
    final partialOnlyFuzzyReady = buildStudent(
      id: 's7',
      name: 'Hadi Kusuma',
      nim: '220007',
      overrideReadiness: const AcademicReadiness(
        fuzzyReadiness: MethodReadiness(
          methodName: 'Fuzzy Tsukamoto',
          isReady: true,
          issues: [],
          completenessStatus: DataCompletenessStatus.complete,
          summaryMessage: 'Siap',
        ),
        fcReadiness: MethodReadiness(
          methodName: 'Forward Chaining',
          isReady: false,
          issues: ['Syarat FC belum terpenuhi'],
          completenessStatus: DataCompletenessStatus.incompleteMultiple,
          summaryMessage: 'Belum siap',
        ),
        overallStatus: DataCompletenessStatus.incompleteMultiple,
      ),
    );
    final failedEvalStudent = buildStudent(
      id: 's8',
      name: 'Indah Sari',
      nim: '220008',
      gpa: 2.95,
      attendance: 80.0,
      selfEfficacy: 2.80,
    );

    final outcomes = <String, FuzzyAnalysisOutcome>{
      's1': fuzzyUseCase(highRisk),
      's2': fuzzyUseCase(medRisk),
      's3': fuzzyUseCase(lowRisk),
      // s4: null outcome -> notAnalyzed
      // s5: incomplete -> incompleteData
      // s6: invalid 0-100 SE -> incompleteData
      // s7: partial ready -> notAnalyzed (Fuzzy ready, FC not ready)
      's8': FuzzyAnalysisOutcome.error(
        readiness: failedEvalStudent.readiness.fuzzyReadiness,
        errorMessage: 'Simulasi gagal engine',
      ),
    };

    final allStudents = [
      highRisk,
      medRisk,
      lowRisk,
      readyUnanalyzed,
      incompleteMissingGpa,
      invalidScale100Se,
      partialOnlyFuzzyReady,
      failedEvalStudent,
    ];

    test('matchesSearch filters case-insensitively by name or NIM', () {
      expect(service.matchesSearch(highRisk, '  budi '), isTrue);
      expect(service.matchesSearch(highRisk, '220001'), isTrue);
      expect(service.matchesSearch(highRisk, '220002'), isFalse);
      expect(service.matchesSearch(highRisk, 'citra'), isFalse);
      expect(service.matchesSearch(highRisk, '   '), isTrue);
    });

    test('resolvePriority handles evaluated, null, incomplete, failed, and invalid SE', () {
      final p1 = service.resolvePriority(highRisk, outcomes['s1']);
      expect(p1.status, StudentPriorityStatus.evaluated);
      expect(p1.priorityCategory, PriorityCategory.high);

      final p4 = service.resolvePriority(readyUnanalyzed, outcomes['s4']);
      expect(p4.status, StudentPriorityStatus.notAnalyzed);
      expect(p4.priorityCategory, isNull);

      final p5 = service.resolvePriority(incompleteMissingGpa, outcomes['s5']);
      expect(p5.status, StudentPriorityStatus.incompleteData);
      expect(p5.priorityCategory, isNull);

      final p6 = service.resolvePriority(invalidScale100Se, outcomes['s6']);
      expect(p6.status, StudentPriorityStatus.incompleteData);
      expect(p6.priorityCategory, isNull);

      final p8 = service.resolvePriority(failedEvalStudent, outcomes['s8']);
      expect(p8.status, StudentPriorityStatus.evaluationFailed);
      expect(p8.priorityCategory, isNull);
    });

    test('applies all 5 filters accurately without coercing failures or incomplete data', () {
      // 1. All
      final allRes = service.apply(
        students: allStudents,
        fuzzyOutcomes: outcomes,
        searchQuery: '',
        filter: StudentDirectoryFilter.all,
      );
      expect(allRes.entries.length, 8);
      expect(allRes.hasAnyEvaluatedFuzzy, isTrue);

      // 2. Ready to analyze (includes asymmetric partialOnlyFuzzyReady s7!)
      final readyRes = service.apply(
        students: allStudents,
        fuzzyOutcomes: outcomes,
        searchQuery: '',
        filter: StudentDirectoryFilter.readyToAnalyze,
      );
      expect(
        readyRes.entries.map((e) => e.profile.respondentId).toList(),
        equals(['s1', 's2', 's3', 's4', 's7', 's8']),
      );

      // 3. Incomplete data (includes s5 null GPA, s6 invalid 0-100 SE, s7 partial FC)
      final incompleteRes = service.apply(
        students: allStudents,
        fuzzyOutcomes: outcomes,
        searchQuery: '',
        filter: StudentDirectoryFilter.incompleteData,
      );
      expect(
        incompleteRes.entries.map((e) => e.profile.respondentId).toList(),
        equals(['s5', 's6', 's7']),
      );

      // 4. Needs attention (strictly Fuzzy high & medium -> s1, s2 only)
      final attentionRes = service.apply(
        students: allStudents,
        fuzzyOutcomes: outcomes,
        searchQuery: '',
        filter: StudentDirectoryFilter.needsAttention,
      );
      expect(
        attentionRes.entries.map((e) => e.profile.respondentId).toList(),
        equals(['s1', 's2']),
      );

      // 5. Not analyzed yet (ready students without evaluated/failed -> s4, s7; excludes s5, s6, s8)
      final unanalyzedRes = service.apply(
        students: allStudents,
        fuzzyOutcomes: outcomes,
        searchQuery: '',
        filter: StudentDirectoryFilter.notAnalyzedYet,
      );
      expect(
        unanalyzedRes.entries.map((e) => e.profile.respondentId).toList(),
        equals(['s4', 's7']),
      );
    });

    test(
      'reports hasAnyEvaluatedFuzzy false when no Fuzzy evaluations exist',
      () {
        final res = service.apply(
          students: [highRisk, medRisk],
          fuzzyOutcomes: const {},
          searchQuery: '',
          filter: StudentDirectoryFilter.needsAttention,
        );
        expect(res.hasAnyEvaluatedFuzzy, isFalse);
        expect(res.entries, isEmpty);
      },
    );
  });
}
