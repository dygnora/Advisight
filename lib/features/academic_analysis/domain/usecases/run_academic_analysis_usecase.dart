import '../../../../core/errors/failure.dart';
import '../../../forward_chaining/domain/config/default_knowledge_base.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../entities/academic_analysis_report.dart';
import '../services/integrated_summary_builder.dart';

/// Orchestrates independent, parallel execution of Fuzzy Tsukamoto and
/// Forward Chaining over a shared [StudentAcademicProfile] without passing
/// inference outputs between the two engines.
class RunAcademicAnalysisUseCase {
  RunAcademicAnalysisUseCase({
    EvaluateFuzzyTsukamotoUseCase? evaluateFuzzyUseCase,
    EvaluateForwardChainingUseCase? evaluateFcUseCase,
    IntegratedSummaryBuilder? summaryBuilder,
  }) : _evaluateFuzzyUseCase =
           evaluateFuzzyUseCase ?? EvaluateFuzzyTsukamotoUseCase(),
       _evaluateFcUseCase =
           evaluateFcUseCase ?? EvaluateForwardChainingUseCase(),
       _summaryBuilder = summaryBuilder ?? const IntegratedSummaryBuilder();

  final EvaluateFuzzyTsukamotoUseCase _evaluateFuzzyUseCase;
  final EvaluateForwardChainingUseCase _evaluateFcUseCase;
  final IntegratedSummaryBuilder _summaryBuilder;

  Future<AcademicAnalysisReport> call(
    StudentAcademicProfile profile, {
    DateTime? analyzedAt,
    KnowledgeBase? overrideKnowledgeBase,
  }) async {
    if (profile.respondentId.trim().isEmpty ||
        profile.fullName.trim().isEmpty) {
      throw const ValidationFailure(
        'Identitas referensi mahasiswa tidak valid untuk menjalankan analisis akademik.',
      );
    }

    final timestamp = analyzedAt ?? DateTime.now();

    late final MethodExecutionOverview<FuzzyAnalysisOutcome> fuzzyExecution;
    late final MethodExecutionOverview<FcAnalysisOutcome> fcExecution;

    // Run both independent branches concurrently with isolated failure handling
    // so an exception in one method never discards the other method's outcome.
    await Future.wait<void>([
      _runFuzzySafely(
        profile,
        timestamp,
      ).then((value) => fuzzyExecution = value),
      _runFcSafely(
        profile,
        timestamp,
        overrideKnowledgeBase: overrideKnowledgeBase,
      ).then((value) => fcExecution = value),
    ]);

    final overallStatus = _resolveOverallStatus(fuzzyExecution, fcExecution);
    final summary = _summaryBuilder.build(
      fuzzyExecution: fuzzyExecution,
      fcExecution: fcExecution,
      overrideKnowledgeBase:
          overrideKnowledgeBase ?? DefaultKnowledgeBase.simulationDraft,
    );

    return AcademicAnalysisReport(
      student: StudentAnalysisReference.fromProfile(profile),
      analyzedAt: timestamp,
      overallStatus: overallStatus,
      readiness: profile.readiness,
      fuzzyExecution: fuzzyExecution,
      fcExecution: fcExecution,
      summary: summary,
    );
  }

  Future<MethodExecutionOverview<FuzzyAnalysisOutcome>> _runFuzzySafely(
    StudentAcademicProfile profile,
    DateTime timestamp,
  ) {
    return Future<MethodExecutionOverview<FuzzyAnalysisOutcome>>(() {
      final readiness = profile.readiness.fuzzyReadiness;
      try {
        final outcome = _evaluateFuzzyUseCase(profile, evaluatedAt: timestamp);
        final status = switch (outcome.status) {
          FuzzyAnalysisExecutionStatus.success => MethodAnalysisStatus.success,
          FuzzyAnalysisExecutionStatus.incompleteData =>
            MethodAnalysisStatus.notReady,
          FuzzyAnalysisExecutionStatus.noActiveRules =>
            MethodAnalysisStatus.noResult,
          FuzzyAnalysisExecutionStatus.error => MethodAnalysisStatus.failed,
        };
        return MethodExecutionOverview<FuzzyAnalysisOutcome>(
          status: status,
          readiness: readiness,
          outcome: outcome,
          errorMessage: outcome.errorMessage,
        );
      } catch (_) {
        return MethodExecutionOverview<FuzzyAnalysisOutcome>(
          status: MethodAnalysisStatus.failed,
          readiness: readiness,
          outcome: null,
          errorMessage: 'Terjadi kesalahan teknis saat menjalankan analisis Fuzzy Tsukamoto.',
        );
      }
    });
  }

  Future<MethodExecutionOverview<FcAnalysisOutcome>> _runFcSafely(
    StudentAcademicProfile profile,
    DateTime timestamp, {
    KnowledgeBase? overrideKnowledgeBase,
  }) {
    return Future<MethodExecutionOverview<FcAnalysisOutcome>>(() {
      final readiness = profile.readiness.fcReadiness;
      try {
        final outcome = _evaluateFcUseCase(
          profile,
          overrideKnowledgeBase: overrideKnowledgeBase,
          evaluatedAt: timestamp,
        );
        final status = switch (outcome.status) {
          FcAnalysisExecutionStatus.success => MethodAnalysisStatus.success,
          FcAnalysisExecutionStatus.incompleteData =>
            MethodAnalysisStatus.notReady,
          FcAnalysisExecutionStatus.noMatchingRule =>
            MethodAnalysisStatus.noResult,
          FcAnalysisExecutionStatus.error => MethodAnalysisStatus.failed,
        };
        return MethodExecutionOverview<FcAnalysisOutcome>(
          status: status,
          readiness: readiness,
          outcome: outcome,
          errorMessage: outcome.errorMessage,
        );
      } catch (_) {
        return MethodExecutionOverview<FcAnalysisOutcome>(
          status: MethodAnalysisStatus.failed,
          readiness: readiness,
          outcome: null,
          errorMessage: 'Terjadi kesalahan teknis saat menjalankan analisis Forward Chaining.',
        );
      }
    });
  }

  OverallAnalysisStatus _resolveOverallStatus(
    MethodExecutionOverview<FuzzyAnalysisOutcome> fuzzy,
    MethodExecutionOverview<FcAnalysisOutcome> fc,
  ) {
    if (fuzzy.isSuccess && fc.isSuccess) {
      return OverallAnalysisStatus.complete;
    }
    if (fuzzy.isSuccess || fc.isSuccess) {
      return OverallAnalysisStatus.partial;
    }
    return OverallAnalysisStatus.unavailable;
  }
}
