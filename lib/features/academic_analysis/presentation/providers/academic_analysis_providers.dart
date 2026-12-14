import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../forward_chaining/presentation/providers/fc_providers.dart';
import '../../../fuzzy_tsukamoto/presentation/providers/fuzzy_providers.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/presentation/providers/student_providers.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/services/integrated_summary_builder.dart';
import '../../domain/usecases/run_academic_analysis_usecase.dart';

/// Holds the currently selected student's `respondentId` so switching between
/// students cleanly isolates cached reports by identity key.
class SelectedStudentIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? respondentId) => state = respondentId;

  void clear() => state = null;
}

final selectedStudentIdProvider =
    NotifierProvider<SelectedStudentIdNotifier, String?>(
      SelectedStudentIdNotifier.new,
    );

final integratedSummaryBuilderProvider = Provider<IntegratedSummaryBuilder>((
  ref,
) {
  return IntegratedSummaryBuilder(
    knowledgeBase: ref.watch(fcKnowledgeBaseProvider),
  );
});

final runAcademicAnalysisUseCaseProvider = Provider<RunAcademicAnalysisUseCase>(
  (ref) {
    return RunAcademicAnalysisUseCase(
      evaluateFuzzyUseCase: ref.watch(evaluateFuzzyTsukamotoUseCaseProvider),
      evaluateFcUseCase: ref.watch(evaluateForwardChainingUseCaseProvider),
      summaryBuilder: ref.watch(integratedSummaryBuilderProvider),
    );
  },
);

Duration? _noRetry(int retryCount, Object error) => null;

/// Runs parallel analysis directly from an already-resolved
/// [StudentAcademicProfile] without querying Supabase again.
final academicAnalysisForProfileProvider =
    FutureProvider.family<AcademicAnalysisReport, StudentAcademicProfile>((
      ref,
      profile,
    ) {
      return ref.watch(runAcademicAnalysisUseCaseProvider).call(profile);
    }, retry: _noRetry);

/// Reuses cached data from [studentAcademicProfilesProvider] (no extra Supabase
/// query) and caches the resulting report per `respondentId` so student changes
/// never mix up reports across selections.
final academicAnalysisByStudentIdProvider =
    FutureProvider.family<AcademicAnalysisReport?, String>((
      ref,
      respondentId,
    ) async {
      final evaluation = await ref.watch(
        studentAcademicProfilesProvider.future,
      );
      StudentAcademicProfile? matched;
      for (final student in evaluation.records) {
        if (student.respondentId == respondentId) {
          matched = student;
          break;
        }
      }
      if (matched == null) return null;
      return ref.watch(runAcademicAnalysisUseCaseProvider).call(matched);
    }, retry: _noRetry);

/// Exposes the active [AcademicAnalysisReport] for [selectedStudentIdProvider]
/// with explicit Riverpod loading/error/data states.
final selectedStudentAnalysisProvider = FutureProvider<AcademicAnalysisReport?>(
  (ref) async {
    final selectedId = ref.watch(selectedStudentIdProvider);
    if (selectedId == null || selectedId.trim().isEmpty) return null;
    return ref.watch(academicAnalysisByStudentIdProvider(selectedId).future);
  },
  retry: _noRetry,
);
