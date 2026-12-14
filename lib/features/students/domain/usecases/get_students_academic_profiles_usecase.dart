import '../../../auth/domain/entities/advisor_profile.dart';
import '../entities/student_academic_profile.dart';
import '../policies/student_access_policy.dart';
import '../repositories/student_academic_repository.dart';

/// Fetches AkademikQ student academic profiles subject to [StudentAccessPolicy].
class GetStudentsAcademicProfilesUseCase {
  const GetStudentsAcademicProfilesUseCase(this._repository);

  final StudentAcademicRepository _repository;

  Future<StudentAccessEvaluation<StudentAcademicProfile>> call({
    required AdvisorProfile advisor,
  }) {
    return _repository.fetchAcademicProfiles(advisor: advisor);
  }
}
