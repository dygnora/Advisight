import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/domain/entities/student_academic_profile.dart';

/// Explicit availability state for Fuzzy Tsukamoto priority aggregation on the Dashboard.
///
/// Prevents confusing unanalyzed or incomplete records with `PriorityCategory.low`.
enum DashboardPriorityAvailability {
  noStudents,
  incompleteDataOnly,
  notAnalyzedYet,
  partial,
  available,
}

/// Preview entry for a student flagged as needing advisor attention based
/// strictly on available Fuzzy Tsukamoto priority results.
class StudentAttentionPreview {
  const StudentAttentionPreview({
    required this.profile,
    required this.fuzzyScore,
    required this.priorityCategory,
    this.subBandLabel,
    this.urgencyFrame,
    required this.headline,
  });

  final StudentAcademicProfile profile;
  final double fuzzyScore;
  final PriorityCategory priorityCategory;
  final String? subBandLabel;
  final String? urgencyFrame;
  final String headline;
}

/// Aggregated statistics and attention preview backing [DashboardScreen].
///
/// Counts for total students and readiness states come directly from
/// [StudentAcademicProfile] data, while priority category counts are `null`
/// whenever Fuzzy evaluations have not yet been computed locally.
class DashboardSummary {
  const DashboardSummary({
    required this.totalStudents,
    required this.readyForBothCount,
    required this.fuzzyReadyCount,
    required this.fcReadyCount,
    required this.incompleteDataCount,
    required this.waitingAttendanceCount,
    required this.incompleteAssessmentCount,
    required this.missingGpaCount,
    required this.analyzedFuzzyCount,
    required this.highPriorityCount,
    required this.mediumPriorityCount,
    required this.lowPriorityCount,
    required this.failedFuzzyCount,
    required this.priorityAvailability,
    required this.isCalculatingPriorities,
    required this.wasBatchTruncated,
    required this.maxBatchSize,
    required this.attentionStudents,
    required this.aggregationLimitationNote,
  });

  final int totalStudents;
  final int readyForBothCount;
  final int fuzzyReadyCount;
  final int fcReadyCount;
  final int incompleteDataCount;
  final int waitingAttendanceCount;
  final int incompleteAssessmentCount;
  final int missingGpaCount;

  /// Number of ready students whose Fuzzy priority has been evaluated locally.
  final int analyzedFuzzyCount;

  /// Nullable until at least one Fuzzy evaluation exists so unanalyzed data is
  /// never misrepresented as `0` or coerced into `Rendah`.
  final int? highPriorityCount;
  final int? mediumPriorityCount;
  final int? lowPriorityCount;
  final int failedFuzzyCount;

  final DashboardPriorityAvailability priorityAvailability;
  final bool isCalculatingPriorities;
  final bool wasBatchTruncated;
  final int maxBatchSize;
  final List<StudentAttentionPreview> attentionStudents;
  final String aggregationLimitationNote;

  int get unanalyzedFuzzyReadyCount {
    final remaining = fuzzyReadyCount - analyzedFuzzyCount - failedFuzzyCount;
    return remaining < 0 ? 0 : remaining;
  }

  bool get hasComputedPriorities =>
      analyzedFuzzyCount > 0 &&
      highPriorityCount != null &&
      mediumPriorityCount != null &&
      lowPriorityCount != null;
}
