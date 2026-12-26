import '../../../../core/constants/app_constants.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../entities/admin_management_models.dart';

/// Contract for Admin-only operations (PA approval, Student provisioning,
/// and flexible per-student PA assignments).
abstract class AdminManagementRepository {
  Future<List<AdminAdvisorAccount>> fetchAdvisors({
    required AdvisorProfile actor,
  });

  Future<void> approveAdvisor({
    required AdvisorProfile actor,
    required String advisorUserId,
  });

  Future<void> rejectAdvisor({
    required AdvisorProfile actor,
    required String advisorUserId,
    required String reason,
  });

  Future<void> setAdvisorStatus({
    required AdvisorProfile actor,
    required String advisorUserId,
    required AdvisorApprovalStatus status,
    String? reason,
  });

  Future<void> deleteAdvisor({
    required AdvisorProfile actor,
    required String advisorUserId,
    required String adminPassword,
  });

  Future<void> resetManagedUserPassword({
    required AdvisorProfile actor,
    required String targetUserId,
    required String newPassword,
  });

  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents({
    required AdvisorProfile actor,
  });

  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts({
    required AdvisorProfile actor,
  });

  Future<StudentProvisioningResult> provisionStudentAccount({
    required AdvisorProfile actor,
    required StudentProvisioningRequest request,
  });

  Future<StudentProvisioningResult> activateStudentAccountsBulk({
    required AdvisorProfile actor,
    required List<String> respondentIds,
  });

  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates({
    required AdvisorProfile actor,
  });

  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    required AdvisorProfile actor,
    String? advisorId,
    String? respondentId,
  });

  Future<void> assignStudentsToAdvisor({
    required AdvisorProfile actor,
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  });

  Future<void> transferStudentAdvisor({
    required AdvisorProfile actor,
    required String respondentId,
    required String newAdvisorId,
    String? note,
  });

  Future<void> unassignStudentAdvisor({
    required AdvisorProfile actor,
    required String respondentId,
    String? note,
  });
}
