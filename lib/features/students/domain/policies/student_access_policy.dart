import '../../../auth/domain/entities/advisor_profile.dart';

/// Indicates how academic student records are scoped for the signed-in role.
enum StudentAccessMode { adminFull, advisorAssigned, studentSelf }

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

/// Policy contract governing which students an authenticated user may view
/// based strictly on their role and verified assignments/links.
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
