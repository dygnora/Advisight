import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../domain/entities/admin_management_models.dart';
import '../../domain/repositories/admin_management_repository.dart';
import '../datasources/admin_remote_datasource.dart';

class AdminManagementRepositoryImpl implements AdminManagementRepository {
  AdminManagementRepositoryImpl(this._remoteDataSource);

  final AdminRemoteDataSource _remoteDataSource;

  void _requireAdmin(AdvisorProfile actor) {
    if (!actor.isAdmin) {
      throw const AuthorizationException(
        'Operasi manajemen hanya diizinkan untuk Admin sistem.',
        'ADMIN_ROLE_REQUIRED',
      );
    }
  }

  Future<T> _guarded<T>(
    AdvisorProfile actor,
    Future<T> Function() action,
  ) async {
    try {
      _requireAdmin(actor);
      return await action();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<List<AdminAdvisorAccount>> fetchAdvisors({
    required AdvisorProfile actor,
  }) => _guarded(actor, _remoteDataSource.fetchAdvisors);

  @override
  Future<void> approveAdvisor({
    required AdvisorProfile actor,
    required String advisorUserId,
  }) => _guarded(actor, () => _remoteDataSource.approveAdvisor(advisorUserId));

  @override
  Future<void> rejectAdvisor({
    required AdvisorProfile actor,
    required String advisorUserId,
    required String reason,
  }) => _guarded(actor, () {
    if (reason.trim().isEmpty) {
      throw const ValidationException('Alasan penolakan wajib diisi.');
    }
    return _remoteDataSource.rejectAdvisor(advisorUserId, reason: reason);
  });

  @override
  Future<void> setAdvisorStatus({
    required AdvisorProfile actor,
    required String advisorUserId,
    required AdvisorApprovalStatus status,
    String? reason,
  }) => _guarded(actor, () {
    return _remoteDataSource.setAdvisorStatus(
      advisorUserId,
      status: status,
      reason: reason,
    );
  });

  @override
  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents({
    required AdvisorProfile actor,
  }) => _guarded(actor, _remoteDataSource.fetchUnlinkedRespondents);

  @override
  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts({
    required AdvisorProfile actor,
  }) => _guarded(actor, _remoteDataSource.fetchLinkedStudentAccounts);

  @override
  Future<StudentProvisioningResult> provisionStudentAccount({
    required AdvisorProfile actor,
    required StudentProvisioningRequest request,
  }) => _guarded(actor, () {
    if (request.respondentId.trim().isEmpty) {
      throw const ValidationException('Responden wajib dipilih.');
    }
    return _remoteDataSource.provisionStudentAccount(request);
  });

  @override
  Future<StudentProvisioningResult> activateStudentAccountsBulk({
    required AdvisorProfile actor,
    required List<String> respondentIds,
  }) => _guarded(actor, () {
    final cleaned = respondentIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (cleaned.isEmpty) {
      throw const ValidationException(
        'Pilih minimal satu mahasiswa untuk diaktifkan.',
      );
    }
    return _remoteDataSource.activateStudentAccountsBulk(cleaned);
  });

  @override
  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates({
    required AdvisorProfile actor,
  }) => _guarded(actor, _remoteDataSource.fetchAssignmentCandidates);

  @override
  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    required AdvisorProfile actor,
    String? advisorId,
    String? respondentId,
  }) => _guarded(
    actor,
    () => _remoteDataSource.fetchAssignmentHistory(
      advisorId: advisorId,
      respondentId: respondentId,
    ),
  );

  @override
  Future<void> assignStudentsToAdvisor({
    required AdvisorProfile actor,
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  }) => _guarded(actor, () {
    if (advisorId.trim().isEmpty) {
      throw const ValidationException('Dosen PA tujuan wajib dipilih.');
    }
    if (respondentIds.isEmpty) {
      throw const ValidationException(
        'Pilih minimal satu mahasiswa untuk ditugaskan.',
      );
    }
    return _remoteDataSource.assignStudentsToAdvisor(
      advisorId: advisorId,
      respondentIds: respondentIds,
      transferExisting: transferExisting,
      note: note,
    );
  });

  @override
  Future<void> transferStudentAdvisor({
    required AdvisorProfile actor,
    required String respondentId,
    required String newAdvisorId,
    String? note,
  }) => _guarded(actor, () {
    if (respondentId.trim().isEmpty || newAdvisorId.trim().isEmpty) {
      throw const ValidationException(
        'Mahasiswa dan Dosen PA tujuan wajib dipilih.',
      );
    }
    return _remoteDataSource.transferStudentAdvisor(
      respondentId: respondentId,
      newAdvisorId: newAdvisorId,
      note: note,
    );
  });

  @override
  Future<void> unassignStudentAdvisor({
    required AdvisorProfile actor,
    required String respondentId,
    String? note,
  }) => _guarded(actor, () {
    if (respondentId.trim().isEmpty) {
      throw const ValidationException('Mahasiswa wajib dipilih.');
    }
    return _remoteDataSource.unassignStudentAdvisor(
      respondentId: respondentId,
      note: note,
    );
  });
}
