import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../fuzzy_tsukamoto/presentation/providers/fuzzy_providers.dart';
import '../../../students/domain/entities/data_completeness.dart';
import '../../../students/domain/entities/student_academic_profile.dart';
import '../../../students/presentation/providers/student_providers.dart';
import '../../domain/entities/dashboard_summary.dart';

/// Semantic indices for top-level [MainShellScreen] destinations.
class ShellTabs {
  const ShellTabs._();

  static const int dashboard = 0;
  static const int students = 1;
  static const int profile = 2;
  static const int adminManagement = 3;
}

/// Optional handoff filter intent passed when quick actions navigate to
/// the Mahasiswa tab (consumed cleanly in FASE 5B).
enum StudentListFilterIntent { all, needsAttention, incompleteData }

class ShellTabNotifier extends Notifier<int> {
  @override
  int build() => ShellTabs.dashboard;

  void setTab(int index) {
    if (index >= 0 && index <= ShellTabs.adminManagement) {
      state = index;
    }
  }
}

final shellTabIndexProvider = NotifierProvider<ShellTabNotifier, int>(
  ShellTabNotifier.new,
);

class StudentListFilterIntentNotifier
    extends Notifier<StudentListFilterIntent> {
  @override
  StudentListFilterIntent build() => StudentListFilterIntent.all;

  void setIntent(StudentListFilterIntent intent) => state = intent;
}

final studentListFilterIntentProvider =
    NotifierProvider<StudentListFilterIntentNotifier, StudentListFilterIntent>(
      StudentListFilterIntentNotifier.new,
    );

/// Controlled, chunked local Fuzzy Tsukamoto summary state for the Dashboard.
///
/// Runs ONLY `EvaluateFuzzyTsukamotoUseCase` on explicit PA request up to
/// [maxBatchLimit] students, without invoking Forward Chaining or querying
/// Supabase redundantly.
class DashboardFuzzyBatchState {
  const DashboardFuzzyBatchState({
    this.outcomesByStudentId = const {},
    this.isRunning = false,
    this.wasTruncated = false,
    this.errorMessage,
  });

  static const int maxBatchLimit = 250;

  final Map<String, FuzzyAnalysisOutcome> outcomesByStudentId;
  final bool isRunning;
  final bool wasTruncated;
  final String? errorMessage;

  DashboardFuzzyBatchState copyWith({
    Map<String, FuzzyAnalysisOutcome>? outcomesByStudentId,
    bool? isRunning,
    bool? wasTruncated,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DashboardFuzzyBatchState(
      outcomesByStudentId: outcomesByStudentId ?? this.outcomesByStudentId,
      isRunning: isRunning ?? this.isRunning,
      wasTruncated: wasTruncated ?? this.wasTruncated,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DashboardFuzzyBatchNotifier extends Notifier<DashboardFuzzyBatchState> {
  @override
  DashboardFuzzyBatchState build() {
    // Reset local summary cache whenever student dataset refreshes.
    ref.watch(studentAcademicProfilesProvider);
    return const DashboardFuzzyBatchState();
  }

  /// Evaluates Fuzzy Tsukamoto priority for ready students locally in small
  /// UI-friendly chunks without touching Forward Chaining or Supabase.
  Future<void> computePriorities(List<StudentAcademicProfile> students) async {
    if (state.isRunning) return;

    final readyStudents = students
        .where((s) => s.isFuzzyReady)
        .toList(growable: false);
    if (readyStudents.isEmpty) return;

    state = state.copyWith(
      isRunning: true,
      wasTruncated:
          readyStudents.length > DashboardFuzzyBatchState.maxBatchLimit,
      clearError: true,
    );

    final useCase = ref.read(evaluateFuzzyTsukamotoUseCaseProvider);
    final updated = Map<String, FuzzyAnalysisOutcome>.from(
      state.outcomesByStudentId,
    );

    try {
      final limit =
          readyStudents.length > DashboardFuzzyBatchState.maxBatchLimit
          ? DashboardFuzzyBatchState.maxBatchLimit
          : readyStudents.length;

      for (var i = 0; i < limit; i++) {
        final profile = readyStudents[i];
        if (!updated.containsKey(profile.respondentId)) {
          updated[profile.respondentId] = useCase(profile);
        }
        // Yield periodically to keep mobile frame rendering smooth.
        if ((i + 1) % 25 == 0 && i + 1 < limit) {
          await Future<void>.delayed(Duration.zero);
        }
      }

      state = state.copyWith(
        outcomesByStudentId: Map.unmodifiable(updated),
        isRunning: false,
      );
    } catch (e) {
      state = state.copyWith(
        outcomesByStudentId: Map.unmodifiable(updated),
        isRunning: false,
        errorMessage: 'Sebagian ringkasan prioritas Fuzzy gagal dihitung: $e',
      );
    }
  }
}

final dashboardFuzzyBatchProvider =
    NotifierProvider<DashboardFuzzyBatchNotifier, DashboardFuzzyBatchState>(
      DashboardFuzzyBatchNotifier.new,
    );

/// Pure builder transforming [StudentAccessEvaluation] + optional local Fuzzy
/// cache into an honest, UI-ready [DashboardSummary].
DashboardSummary buildDashboardSummary({
  required List<StudentAcademicProfile> students,
  required DashboardFuzzyBatchState batchState,
}) {
  final total = students.length;
  var readyBoth = 0;
  var fuzzyReady = 0;
  var fcReady = 0;
  var incomplete = 0;
  var waitingAtt = 0;
  var incompleteAssess = 0;
  var missingGpa = 0;

  var analyzedFuzzy = 0;
  var highCount = 0;
  var mediumCount = 0;
  var lowCount = 0;
  var failedFuzzy = 0;
  final attention = <StudentAttentionPreview>[];

  for (final s in students) {
    if (s.readiness.isBothReady) readyBoth++;
    if (s.isFuzzyReady) fuzzyReady++;
    if (s.isFcReady) fcReady++;

    if (!s.readiness.isBothReady) {
      incomplete++;
      switch (s.readiness.overallStatus) {
        case DataCompletenessStatus.waitingAttendance:
          waitingAtt++;
        case DataCompletenessStatus.incompleteAssessment:
          incompleteAssess++;
        case DataCompletenessStatus.missingGpa:
          missingGpa++;
        case DataCompletenessStatus.incompleteMultiple:
        case DataCompletenessStatus.complete:
          break;
      }
    }

    final outcome = batchState.outcomesByStudentId[s.respondentId];
    if (outcome != null && s.isFuzzyReady) {
      if (outcome.isSuccess && outcome.result != null) {
        analyzedFuzzy++;
        final category = outcome.result!.priorityCategory;
        final score = outcome.result!.finalScore;
        switch (category) {
          case PriorityCategory.high:
            highCount++;
          case PriorityCategory.medium:
            mediumCount++;
          case PriorityCategory.low:
            lowCount++;
          case null:
            failedFuzzy++;
        }
        if ((category == PriorityCategory.high ||
                category == PriorityCategory.medium) &&
            score != null) {
          attention.add(
            StudentAttentionPreview(
              profile: s,
              fuzzyScore: score,
              priorityCategory: category!,
              subBandLabel: outcome.guidance?.subBandLabel,
              urgencyFrame: outcome.guidance?.urgencyFrame,
              headline:
                  outcome.guidance?.headline ??
                  'Prioritas Pendampingan ${category.label}',
            ),
          );
        }
      } else if (outcome.status == FuzzyAnalysisExecutionStatus.error ||
          outcome.status == FuzzyAnalysisExecutionStatus.noActiveRules) {
        failedFuzzy++;
      }
    }
  }

  attention.sort((a, b) => b.fuzzyScore.compareTo(a.fuzzyScore));

  final DashboardPriorityAvailability availability;
  if (total == 0) {
    availability = DashboardPriorityAvailability.noStudents;
  } else if (fuzzyReady == 0) {
    availability = DashboardPriorityAvailability.incompleteDataOnly;
  } else if (analyzedFuzzy == 0) {
    availability = DashboardPriorityAvailability.notAnalyzedYet;
  } else if (analyzedFuzzy < fuzzyReady || incomplete > 0 || failedFuzzy > 0) {
    availability = DashboardPriorityAvailability.partial;
  } else {
    availability = DashboardPriorityAvailability.available;
  }

  final hasAnyFuzzy = analyzedFuzzy > 0;
  final limitationNote =
      'Basis data AkademikQ saat ini belum menyediakan tabel riwayat atau '
      'agregasi skor analisis tersimpan. Jumlah prioritas Tinggi/Sedang/Rendah '
      'hanya mencerminkan evaluasi Fuzzy Tsukamoto yang dijalankan secara lokal '
      'pada sesi ini (tanpa Forward Chaining massal).';

  return DashboardSummary(
    totalStudents: total,
    readyForBothCount: readyBoth,
    fuzzyReadyCount: fuzzyReady,
    fcReadyCount: fcReady,
    incompleteDataCount: incomplete,
    waitingAttendanceCount: waitingAtt,
    incompleteAssessmentCount: incompleteAssess,
    missingGpaCount: missingGpa,
    analyzedFuzzyCount: analyzedFuzzy,
    highPriorityCount: hasAnyFuzzy ? highCount : null,
    mediumPriorityCount: hasAnyFuzzy ? mediumCount : null,
    lowPriorityCount: hasAnyFuzzy ? lowCount : null,
    failedFuzzyCount: failedFuzzy,
    priorityAvailability: availability,
    isCalculatingPriorities: batchState.isRunning,
    wasBatchTruncated: batchState.wasTruncated,
    maxBatchSize: DashboardFuzzyBatchState.maxBatchLimit,
    attentionStudents: List.unmodifiable(attention.take(5).toList()),
    aggregationLimitationNote: limitationNote,
  );
}

/// Derives an honest, reactive [DashboardSummary] from the cached
/// [studentAcademicProfilesProvider] and local [dashboardFuzzyBatchProvider]
/// without triggering redundant Supabase queries or full Forward Chaining sweeps.
final dashboardSummaryProvider = Provider<AsyncValue<DashboardSummary>>((ref) {
  final profilesAsync = ref.watch(studentAcademicProfilesProvider);
  final batchState = ref.watch(dashboardFuzzyBatchProvider);
  return profilesAsync.whenData(
    (evaluation) => buildDashboardSummary(
      students: evaluation.records,
      batchState: batchState,
    ),
  );
});
