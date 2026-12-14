import '../../../auth/domain/entities/advisor_profile.dart';

/// Indicates whether the active student access policy restricts data by
/// advisor-student assignment or runs in unscoped development testing mode.
enum StudentAccessMode { developmentUnscoped, productionAdvisorScoped }

class StudentAccessEvaluation<T> {
  const StudentAccessEvaluation({
    required this.records,
    required this.accessMode,
    required this.isAdvisorScoped,
    required this.noticeMessage,
  });

  final List<T> records;
  final StudentAccessMode accessMode;
  final bool isAdvisorScoped;
  final String noticeMessage;
}

/// Policy contract governing which students an authenticated Dosen PA may view.
///
/// Designed so the temporary development-only [DevelopmentAllStudentsPolicy]
/// can be replaced cleanly with `AssignedAdvisorPolicy` once PA-student mapping
/// and RLS policies are approved in Supabase.
abstract class StudentAccessPolicy {
  StudentAccessMode get accessMode;
  bool get isAdvisorScoped;

  void ensureAuthorized(AdvisorProfile advisor);

  Future<StudentAccessEvaluation<T>> apply<T>({
    required AdvisorProfile advisor,
    required List<T> records,
    required String Function(T record) respondentIdSelector,
  });
}
