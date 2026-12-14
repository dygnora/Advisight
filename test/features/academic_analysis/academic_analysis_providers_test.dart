import 'dart:async';

import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/academic_analysis/domain/entities/academic_analysis_report.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/academic_analysis/presentation/providers/academic_analysis_providers.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingOrchestrator extends RunAcademicAnalysisUseCase {
  int callCount = 0;
  final List<String> analyzedIds = [];

  @override
  Future<AcademicAnalysisReport> call(
    StudentAcademicProfile profile, {
    DateTime? analyzedAt,
    overrideKnowledgeBase,
  }) {
    callCount++;
    analyzedIds.add(profile.respondentId);
    return super.call(
      profile,
      analyzedAt: analyzedAt,
      overrideKnowledgeBase: overrideKnowledgeBase,
    );
  }
}

void main() {
  const validator = ValidateAcademicReadinessUseCase();

  StudentAcademicProfile makeStudent({
    required String id,
    required String name,
    required double gpa,
    required double attendance,
    required double selfEfficacy,
  }) {
    final readiness = validator(
      AcademicMetricsInput(
        gpa: gpa,
        assessmentStatus: AssessmentStatus.locked,
        completedSemesters: 4,
        attendanceAverage: attendance,
        attendanceCompletionStatus: AttendanceStatus.complete,
        selfEfficacyScore: selfEfficacy,
        answeredQuestionsCount: 16,
        totalActiveQuestionsCount: 16,
      ),
    );
    return StudentAcademicProfile(
      respondentId: id,
      respondentCode: 'CODE-$id',
      fullName: name,
      nim: '220$id',
      classType: ClassType.reguler,
      cohortYear: 2022,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'c-1',
      concentrationName: 'Sistem Cerdas',
      gpa: gpa,
      assessmentStatus: AssessmentStatus.locked,
      completedSemesters: 4,
      attendanceAverage: attendance,
      attendanceCompletionStatus: AttendanceStatus.complete,
      selfEfficacyScore: selfEfficacy,
      answeredQuestionsCount: 16,
      totalActiveQuestionsCount: 16,
      readiness: readiness,
    );
  }

  group('Academic Analysis Riverpod Providers', () {
    test('reuses cached student list, caches per student, and isolates selected student switches', () async {
      var studentFetchCount = 0;
      final orchestrator = _CountingOrchestrator();
      final students = [
        makeStudent(
          id: 's-1',
          name: 'Mahasiswa Prioritas Tinggi',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        ),
        makeStudent(
          id: 's-2',
          name: 'Mahasiswa Kondisi Stabil',
          gpa: 3.80,
          attendance: 96.0,
          selfEfficacy: 3.80,
        ),
      ];

      final container = ProviderContainer(
        overrides: [
          studentAcademicProfilesProvider.overrideWith((ref) async {
            studentFetchCount++;
            return StudentAccessEvaluation<StudentAcademicProfile>(
              records: students,
              accessMode: StudentAccessMode.developmentUnscoped,
              isAdvisorScoped: false,
              noticeMessage: 'Mode development',
            );
          }),
          runAcademicAnalysisUseCaseProvider.overrideWithValue(orchestrator),
        ],
      );
      addTearDown(container.dispose);

      // Initially nothing selected
      expect(
        await container.read(selectedStudentAnalysisProvider.future),
        isNull,
      );
      expect(studentFetchCount, 0);

      // Select student s-1
      container.read(selectedStudentIdProvider.notifier).select('s-1');
      final report1 = await container.read(
        selectedStudentAnalysisProvider.future,
      );
      expect(report1, isNotNull);
      expect(report1!.student.respondentId, 's-1');
      expect(
        report1.fcOutcome!.result!.firedRuleCodes,
        equals(['R01', 'R05', 'R10', 'R11', 'R14']),
      );
      expect(studentFetchCount, 1);
      expect(orchestrator.callCount, 1);

      // Re-reading the same student uses cache without extra Supabase query or inference
      final cached1 = await container.read(
        academicAnalysisByStudentIdProvider('s-1').future,
      );
      expect(identical(cached1, report1), isTrue);
      expect(studentFetchCount, 1);
      expect(orchestrator.callCount, 1);

      // Switch selection to student s-2 -> zero mix-up with s-1, still 1 student fetch
      container.read(selectedStudentIdProvider.notifier).select('s-2');
      final report2 = await container.read(
        selectedStudentAnalysisProvider.future,
      );
      expect(report2, isNotNull);
      expect(report2!.student.respondentId, 's-2');
      expect(report2.fuzzyOutcome!.result!.finalScore, closeTo(0.0, 1e-12));
      expect(report2.fcOutcome!.result!.firedRuleCodes, equals(['R06', 'R15']));
      expect(studentFetchCount, 1);
      expect(orchestrator.callCount, 2);

      // Unknown student ID resolves cleanly to null
      final missing = await container.read(
        academicAnalysisByStudentIdProvider('unknown-id').future,
      );
      expect(missing, isNull);
      expect(studentFetchCount, 1);
    });

    test(
      'propagates loading and error states explicitly from student provider',
      () async {
        final completer =
            Completer<StudentAccessEvaluation<StudentAcademicProfile>>();

        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            studentAcademicProfilesProvider.overrideWith(
              (ref) => completer.future,
            ),
          ],
        );
        addTearDown(container.dispose);

        container.read(selectedStudentIdProvider.notifier).select('s-1');
        final sub = container.listen(
          selectedStudentAnalysisProvider,
          (_, _) {},
        );
        addTearDown(sub.close);

        // Loading state while waiting for student list
        expect(sub.read().isLoading, isTrue);

        final future = container.read(selectedStudentAnalysisProvider.future);
        // Error state when authorization / data source fails
        completer.completeError(
          const AuthorizationFailure('Akses mahasiswa ditolak.'),
        );
        await expectLater(future, throwsA(isA<AuthorizationFailure>()));
        await Future<void>.delayed(Duration.zero);
        expect(sub.read().hasError, isTrue);
        expect(sub.read().error, isA<AuthorizationFailure>());
      },
    );
  });
}
