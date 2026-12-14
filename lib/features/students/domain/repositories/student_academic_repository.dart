import '../../../auth/domain/entities/advisor_profile.dart';
import '../entities/instrument_reference.dart';
import '../entities/student_academic_profile.dart';
import '../policies/student_access_policy.dart';

/// Read-only domain repository for fetching AkademikQ student academic data.
abstract class StudentAcademicRepository {
  Future<StudentAccessEvaluation<StudentAcademicProfile>>
  fetchAcademicProfiles({required AdvisorProfile advisor});

  Future<InstrumentReference?> fetchActiveInstrumentReference();
}
