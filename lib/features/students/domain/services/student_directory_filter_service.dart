import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../entities/student_academic_profile.dart';

/// Directory filters for Academic Advisors (Dosen PA).
enum StudentDirectoryFilter {
  all('Semua Mahasiswa'),
  readyToAnalyze('Siap Dianalisis'),
  incompleteData('Data Belum Lengkap'),
  needsAttention('Perlu Pendampingan'),
  notAnalyzedYet('Belum Dianalisis');

  const StudentDirectoryFilter(this.label);

  final String label;
}

/// Explicit Fuzzy Tsukamoto priority state for a single student record,
/// strictly separating `notAnalyzed`, `incompleteData`, and `evaluationFailed`
/// from `PriorityCategory.low`.
enum StudentPriorityStatus {
  evaluated,
  notAnalyzed,
  incompleteData,
  evaluationFailed,
}

class StudentPrioritySnapshot {
  const StudentPrioritySnapshot({
    required this.status,
    this.priorityCategory,
    this.finalScore,
    this.guidance,
    this.errorMessage,
  });

  final StudentPriorityStatus status;
  final PriorityCategory? priorityCategory;
  final double? finalScore;
  final MentoringGuidance? guidance;
  final String? errorMessage;
}

class StudentDirectoryEntry {
  const StudentDirectoryEntry({required this.profile, required this.priority});

  final StudentAcademicProfile profile;
  final StudentPrioritySnapshot priority;
}

class StudentDirectoryResult {
  const StudentDirectoryResult({
    required this.totalCount,
    required this.entries,
    required this.countsByFilter,
    required this.hasAnyEvaluatedFuzzy,
    required this.activeFilter,
    required this.searchQuery,
  });

  final int totalCount;
  final List<StudentDirectoryEntry> entries;
  final Map<StudentDirectoryFilter, int> countsByFilter;
  final bool hasAnyEvaluatedFuzzy;
  final StudentDirectoryFilter activeFilter;
  final String searchQuery;
}

/// Pure, testable search, filter, and priority-resolution logic for the
/// Advisight student directory without running batch inference.
class StudentDirectoryFilterService {
  const StudentDirectoryFilterService();

  /// Resolves a student's priority status purely from `profile.readiness`
  /// and an optional already-available [FuzzyAnalysisOutcome].
  StudentPrioritySnapshot resolvePriority(
    StudentAcademicProfile profile,
    FuzzyAnalysisOutcome? cachedOutcome,
  ) {
    if (!profile.isFuzzyReady) {
      return const StudentPrioritySnapshot(
        status: StudentPriorityStatus.incompleteData,
      );
    }

    if (cachedOutcome == null) {
      return const StudentPrioritySnapshot(
        status: StudentPriorityStatus.notAnalyzed,
      );
    }

    if (cachedOutcome.isSuccess &&
        cachedOutcome.result != null &&
        cachedOutcome.result!.priorityCategory != null) {
      return StudentPrioritySnapshot(
        status: StudentPriorityStatus.evaluated,
        priorityCategory: cachedOutcome.result!.priorityCategory,
        finalScore: cachedOutcome.result!.finalScore,
        guidance: cachedOutcome.guidance,
      );
    }

    if (cachedOutcome.status == FuzzyAnalysisExecutionStatus.error ||
        cachedOutcome.status == FuzzyAnalysisExecutionStatus.noActiveRules) {
      return StudentPrioritySnapshot(
        status: StudentPriorityStatus.evaluationFailed,
        errorMessage:
            cachedOutcome.errorMessage ??
            'Evaluasi Fuzzy Tsukamoto gagal diproses.',
      );
    }

    return const StudentPrioritySnapshot(
      status: StudentPriorityStatus.notAnalyzed,
    );
  }

  /// Case-insensitive directory lookup by student name or NIM.
  bool matchesSearch(StudentAcademicProfile profile, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    return profile.fullName.toLowerCase().contains(query) ||
        profile.nim.toLowerCase().contains(query);
  }

  /// Evaluates each directory filter independently without equating Fuzzy
  /// readiness with Forward Chaining readiness or coercing failures/nulls.
  bool matchesFilter(
    StudentDirectoryEntry entry,
    StudentDirectoryFilter filter,
  ) {
    final readiness = entry.profile.readiness;
    final priority = entry.priority;

    return switch (filter) {
      StudentDirectoryFilter.all => true,
      StudentDirectoryFilter.readyToAnalyze => readiness.isAnyReady,
      StudentDirectoryFilter.incompleteData => !readiness.isBothReady,
      StudentDirectoryFilter.needsAttention =>
        priority.status == StudentPriorityStatus.evaluated &&
            (priority.priorityCategory == PriorityCategory.high ||
                priority.priorityCategory == PriorityCategory.medium),
      StudentDirectoryFilter.notAnalyzedYet =>
        readiness.isAnyReady &&
            priority.status != StudentPriorityStatus.evaluated &&
            priority.status != StudentPriorityStatus.evaluationFailed,
    };
  }

  StudentDirectoryResult apply({
    required List<StudentAcademicProfile> students,
    required Map<String, FuzzyAnalysisOutcome> fuzzyOutcomes,
    required String searchQuery,
    required StudentDirectoryFilter filter,
  }) {
    final allEntries = <StudentDirectoryEntry>[
      for (final student in students)
        StudentDirectoryEntry(
          profile: student,
          priority: resolvePriority(
            student,
            fuzzyOutcomes[student.respondentId],
          ),
        ),
    ];

    final hasAnyEvaluated = allEntries.any(
      (e) => e.priority.status == StudentPriorityStatus.evaluated,
    );

    final searchMatched = allEntries
        .where((e) => matchesSearch(e.profile, searchQuery))
        .toList(growable: false);

    final counts = <StudentDirectoryFilter, int>{
      for (final f in StudentDirectoryFilter.values) f: 0,
    };
    for (final entry in searchMatched) {
      for (final f in StudentDirectoryFilter.values) {
        if (matchesFilter(entry, f)) {
          counts[f] = (counts[f] ?? 0) + 1;
        }
      }
    }

    final filtered = searchMatched
        .where((e) => matchesFilter(e, filter))
        .toList(growable: false);

    return StudentDirectoryResult(
      totalCount: students.length,
      entries: List.unmodifiable(filtered),
      countsByFilter: Map.unmodifiable(counts),
      hasAnyEvaluatedFuzzy: hasAnyEvaluated,
      activeFilter: filter,
      searchQuery: searchQuery,
    );
  }
}
