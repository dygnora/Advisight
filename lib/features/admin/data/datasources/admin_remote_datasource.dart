import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/admin_management_models.dart';

/// Supabase backend adapter for Admin multi-role RPCs and Edge Function.
///
/// Operations targeting FASE 4 RPCs/Edge Functions fail explicitly with
/// `'BACKEND_PHASE4_REQUIRED'` if the production backend objects have not yet
/// been deployed, never fabricating client-side state.
abstract class AdminRemoteDataSource {
  Future<List<AdminAdvisorAccount>> fetchAdvisors();
  Future<void> approveAdvisor(String advisorUserId);
  Future<void> rejectAdvisor(String advisorUserId, {required String reason});
  Future<void> setAdvisorStatus(
    String advisorUserId, {
    required AdvisorApprovalStatus status,
    String? reason,
  });
  Future<void> deleteAdvisor({
    required String advisorUserId,
    required String adminPassword,
  });
  Future<void> resetManagedUserPassword({
    required String targetUserId,
    required String newPassword,
  });
  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents();
  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts();
  Future<StudentProvisioningResult> provisionStudentAccount(
    StudentProvisioningRequest request,
  );
  Future<StudentProvisioningResult> activateStudentAccountsBulk(
    List<String> respondentIds,
  );
  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates();
  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    String? advisorId,
    String? respondentId,
  });
  Future<void> assignStudentsToAdvisor({
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  });
  Future<void> transferStudentAdvisor({
    required String respondentId,
    required String newAdvisorId,
    String? note,
  });
  Future<void> unassignStudentAdvisor({
    required String respondentId,
    String? note,
  });
}

class SupabaseAdminRemoteDataSource implements AdminRemoteDataSource {
  SupabaseAdminRemoteDataSource(this._client);

  final SupabaseClient _client;

  Never _rethrowMappedPostgrest(PostgrestException e) {
    if (e.code == 'PGRST202' || e.code == '42883' || e.code == '42P01') {
      throw const ServerException(
        'Backend manajemen multi-role belum terpasang pada database (menunggu FASE 4).',
        'BACKEND_PHASE4_REQUIRED',
      );
    }
    if (e.code == '42501') {
      throw const AuthorizationException(
        'Akses ditolak oleh kebijakan keamanan backend.',
        'ADMIN_REQUIRED',
      );
    }
    throw ServerException(
      e.message.isNotEmpty
          ? e.message
          : 'Permintaan manajemen admin gagal diproses backend.',
      e.code,
    );
  }

  List<Map<String, dynamic>> _asRowList(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  @override
  Future<List<AdminAdvisorAccount>> fetchAdvisors() async {
    try {
      final raw = await _client.rpc('admin_list_advisors');
      return _asRowList(raw).map(AdminAdvisorAccount.fromJson).toList();
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> approveAdvisor(String advisorUserId) async {
    try {
      await _client.rpc(
        'admin_approve_advisor',
        params: {'p_advisor_user_id': advisorUserId},
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> rejectAdvisor(
    String advisorUserId, {
    required String reason,
  }) async {
    try {
      await _client.rpc(
        'admin_reject_advisor',
        params: {
          'p_advisor_user_id': advisorUserId,
          'p_reason': reason.trim(),
        },
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> setAdvisorStatus(
    String advisorUserId, {
    required AdvisorApprovalStatus status,
    String? reason,
  }) async {
    try {
      await _client.rpc(
        'admin_set_advisor_status',
        params: {
          'p_advisor_user_id': advisorUserId,
          'p_status': status.dbValue,
          'p_reason': reason?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> deleteAdvisor({
    required String advisorUserId,
    required String adminPassword,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'admin-delete-advisor',
        body: <String, dynamic>{
          'advisor_user_id': advisorUserId,
          'admin_password': adminPassword,
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal menghapus akun Dosen PA (${response.status}).';
        if (response.status == 401) {
          throw AuthenticationException(msg, 'ADMIN_PASSWORD_INVALID');
        }
        if (response.status == 403) {
          throw AuthorizationException(msg, 'ADMIN_REQUIRED');
        }
        throw ServerException(msg, 'DELETE_ADVISOR_FAILED');
      }
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'Gagal menghapus akun Dosen PA.');
      if (e.status == 401) {
        throw AuthenticationException(msg, 'ADMIN_PASSWORD_INVALID');
      }
      if (e.status == 403) {
        throw AuthorizationException(msg, 'ADMIN_REQUIRED');
      }
      throw ServerException(msg, 'DELETE_ADVISOR_FAILED');
    }
  }

  @override
  Future<void> resetManagedUserPassword({
    required String targetUserId,
    required String newPassword,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'admin-reset-user-password',
        body: <String, dynamic>{
          'target_user_id': targetUserId,
          'new_password': newPassword,
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal mengubah kata sandi akun (${response.status}).';
        if (response.status == 403) {
          throw AuthorizationException(msg, 'ADMIN_REQUIRED');
        }
        if (response.status == 400) {
          throw ValidationException(msg, 'INVALID_PASSWORD_RESET');
        }
        throw ServerException(msg, 'ADMIN_RESET_PASSWORD_FAILED');
      }
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'Gagal mengubah kata sandi akun.');
      if (e.status == 403) {
        throw AuthorizationException(msg, 'ADMIN_REQUIRED');
      }
      if (e.status == 400) {
        throw ValidationException(msg, 'INVALID_PASSWORD_RESET');
      }
      throw ServerException(msg, 'ADMIN_RESET_PASSWORD_FAILED');
    }
  }

  @override
  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents() async {
    try {
      final raw = await _client.rpc('admin_list_unlinked_respondents');
      return _asRowList(raw).map(UnlinkedRespondentCandidate.fromJson).toList();
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts() async {
    try {
      final raw = await _client.rpc('admin_list_student_accounts');
      return _asRowList(raw).map(LinkedStudentAccount.fromJson).toList();
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<StudentProvisioningResult> provisionStudentAccount(
    StudentProvisioningRequest request,
  ) => _invokeStudentActivation(<String, dynamic>{
    'respondent_id': request.respondentId,
  });

  @override
  Future<StudentProvisioningResult> activateStudentAccountsBulk(
    List<String> respondentIds,
  ) => _invokeStudentActivation(<String, dynamic>{
    'respondent_ids': respondentIds,
  });

  Future<StudentProvisioningResult> _invokeStudentActivation(
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _client.functions.invoke(
        'create-student-account',
        body: body,
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal mengaktifkan akun mahasiswa (${response.status}).';
        throw ServerException(msg, 'STUDENT_PROVISIONING_FAILED');
      }

      if (data is Map) {
        return StudentProvisioningResult.fromJson(
          Map<String, dynamic>.from(data),
        );
      }

      throw const ServerException(
        'Respons server aktivasi akun mahasiswa tidak valid.',
        'INVALID_RESPONSE',
      );
    } on FunctionException catch (e) {
      if (e.status == 404) {
        throw const ServerException(
          'Edge Function create-student-account belum dideploy.',
          'BACKEND_PHASE4_REQUIRED',
        );
      }
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (details?.toString() ??
                'Edge Function aktivasi akun mahasiswa gagal (${e.status}).');
      if (e.status == 403) {
        throw AuthorizationException(msg, 'ADMIN_REQUIRED');
      }
      throw ServerException(msg, 'EDGE_FUNCTION_ERROR');
    }
  }

  @override
  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates() async {
    try {
      final raw = await _client.rpc('admin_list_assignment_candidates');
      return _asRowList(raw).map(AdminAssignmentCandidate.fromJson).toList();
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    String? advisorId,
    String? respondentId,
  }) async {
    try {
      final raw = await _client.rpc(
        'admin_list_assignment_history',
        params: {
          'p_advisor_id': ?advisorId,
          'p_respondent_id': ?respondentId,
        },
      );
      return _asRowList(raw)
          .map(AdvisorAssignmentHistoryItem.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> assignStudentsToAdvisor({
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  }) async {
    try {
      await _client.rpc(
        'admin_assign_students_to_advisor',
        params: {
          'p_advisor_id': advisorId,
          'p_respondent_ids': respondentIds,
          'p_transfer_existing': transferExisting,
          'p_note': note?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> transferStudentAdvisor({
    required String respondentId,
    required String newAdvisorId,
    String? note,
  }) async {
    try {
      await _client.rpc(
        'admin_transfer_student_advisor',
        params: {
          'p_respondent_id': respondentId,
          'p_new_advisor_id': newAdvisorId,
          'p_note': note?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }

  @override
  Future<void> unassignStudentAdvisor({
    required String respondentId,
    String? note,
  }) async {
    try {
      await _client.rpc(
        'admin_unassign_student_advisor',
        params: {
          'p_respondent_id': respondentId,
          'p_note': note?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      _rethrowMappedPostgrest(e);
    }
  }
}
