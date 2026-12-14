import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../dashboard/presentation/providers/dashboard_providers.dart';
import '../../domain/entities/student_academic_profile.dart';
import '../../domain/services/student_directory_filter_service.dart';
import 'student_providers.dart';

class StudentSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final studentSearchQueryProvider =
    NotifierProvider<StudentSearchQueryNotifier, String>(
      StudentSearchQueryNotifier.new,
    );

class StudentDirectoryFilterNotifier extends Notifier<StudentDirectoryFilter> {
  @override
  StudentDirectoryFilter build() {
    ref.listen<StudentListFilterIntent>(studentListFilterIntentProvider, (
      _,
      intent,
    ) {
      state = _mapIntent(intent);
    });
    return _mapIntent(ref.read(studentListFilterIntentProvider));
  }

  static StudentDirectoryFilter _mapIntent(StudentListFilterIntent intent) {
    return switch (intent) {
      StudentListFilterIntent.all => StudentDirectoryFilter.all,
      StudentListFilterIntent.needsAttention =>
        StudentDirectoryFilter.needsAttention,
      StudentListFilterIntent.incompleteData =>
        StudentDirectoryFilter.incompleteData,
    };
  }

  void setFilter(StudentDirectoryFilter filter) => state = filter;

  void applyIntent(StudentListFilterIntent intent) {
    state = _mapIntent(intent);
  }

  void reset() => state = StudentDirectoryFilter.all;
}

final studentDirectoryFilterProvider =
    NotifierProvider<StudentDirectoryFilterNotifier, StudentDirectoryFilter>(
      StudentDirectoryFilterNotifier.new,
    );

final studentDirectoryFilterServiceProvider =
    Provider<StudentDirectoryFilterService>((ref) {
      return const StudentDirectoryFilterService();
    });

/// Derives searched and filtered directory entries using already-cached
/// [studentAcademicProfilesProvider] and already-computed [dashboardFuzzyBatchProvider]
/// without triggering mass Fuzzy/Forward Chaining evaluations.
final studentDirectoryResultProvider =
    Provider<AsyncValue<StudentDirectoryResult>>((ref) {
      final profilesAsync = ref.watch(studentAcademicProfilesProvider);
      final batchState = ref.watch(dashboardFuzzyBatchProvider);
      final query = ref.watch(studentSearchQueryProvider);
      final activeFilter = ref.watch(studentDirectoryFilterProvider);
      final filterService = ref.watch(studentDirectoryFilterServiceProvider);

      return profilesAsync.whenData(
        (evaluation) => filterService.apply(
          students: evaluation.records,
          fuzzyOutcomes: batchState.outcomesByStudentId,
          searchQuery: query,
          filter: activeFilter,
        ),
      );
    });

/// Resolves a single student from cached [studentAcademicProfilesProvider] by
/// `respondentId` without issuing additional Supabase queries.
final studentProfileByIdProvider =
    Provider.family<AsyncValue<StudentAcademicProfile?>, String>((
      ref,
      respondentId,
    ) {
      final profilesAsync = ref.watch(studentAcademicProfilesProvider);
      return profilesAsync.whenData((evaluation) {
        for (final student in evaluation.records) {
          if (student.respondentId == respondentId) return student;
        }
        return null;
      });
    });
