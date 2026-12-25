import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/pa_registration_result.dart';
import '../models/advisor_profile_model.dart';

/// Supabase remote data source for Advisight multi-role authentication,
/// PA self-registration, and role metadata lookup.
abstract class AuthRemoteDataSource {
  Stream<bool> watchAuthenticatedState();
  bool get isAuthenticated;
  String? get currentUserId;
  Future<AdvisorProfileModel> signIn({
    required String email,
    required String password,
  });
  Future<void> signOut();
  Future<AdvisorProfileModel?> fetchCurrentProfile();
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  });
  Future<void> resendVerificationEmail({required String email});
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  });
}

class SupabaseAuthRemoteDataSource implements AuthRemoteDataSource {
  SupabaseAuthRemoteDataSource(this._client);

  final SupabaseClient _client;

  @override
  Stream<bool> watchAuthenticatedState() {
    return _client.auth.onAuthStateChange.map((event) => event.session != null);
  }

  @override
  bool get isAuthenticated => _client.auth.currentSession != null;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<AdvisorProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user ?? _client.auth.currentUser;
    if (user == null) {
      throw const AuthenticationException(
        'Sesi autentikasi tidak ditemukan setelah login.',
      );
    }

    final profile = await fetchCurrentProfile();
    if (profile == null) {
      await _client.auth.signOut();
      throw const AuthorizationException(
        'Akun ini belum terdaftar pada profil Advisight.',
        'PROFILE_NOT_FOUND',
      );
    }

    return profile;
  }

  Future<void> _ensureSupportedRole(AdvisorProfileModel profile) async {
    if (profile.role == AppUserRole.unsupported) {
      try {
        await _client.auth.signOut();
      } catch (_) {
        // Ignore signOut transport errors; fail-closed exception still fires.
      }
      throw const AuthorizationException(
        AppConstants.unsupportedRoleRejectedMessage,
        AppConstants.unsupportedRoleForbiddenCode,
      );
    }
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  Future<AdvisorProfileModel?> fetchCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final data = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (data == null) return null;
    final role = AppUserRole.fromDb(data['role'] as String?);
    final isEmailVerified = user.emailConfirmedAt != null;

    AdvisorApprovalStatus? approvalStatus;
    String? rejectionReason;
    String? identityNote;
    Set<String>? assignedRespondentIds;
    String? linkedRespondentId;
    var isStudentAccountActive = false;

    if (role == AppUserRole.advisor) {
      final advisorState = await _fetchAdvisorStateSafely(user.id);
      approvalStatus = advisorState.approvalStatus;
      rejectionReason = advisorState.rejectionReason;
      identityNote = advisorState.identityNote;
      assignedRespondentIds =
          approvalStatus == AdvisorApprovalStatus.approved && isEmailVerified
          ? await _fetchAssignedRespondentIdsSafely(user.id)
          : const <String>{};
    } else if (role == AppUserRole.student) {
      final studentState = await _fetchStudentAccountSafely(user.id);
      linkedRespondentId = studentState.respondentId;
      isStudentAccountActive = studentState.isActive;
    }

    final profile = AdvisorProfileModel.fromJson(
      data,
      email: user.email,
      isEmailVerified: isEmailVerified,
      approvalStatus: approvalStatus,
      rejectionReason: rejectionReason,
      identityNote: identityNote,
      assignedRespondentIds: assignedRespondentIds,
      linkedRespondentId: linkedRespondentId,
      isStudentAccountActive: isStudentAccountActive,
    );
    await _ensureSupportedRole(profile);
    return profile;
  }

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) async {
    final cleanEmail = email.trim();
    final cleanName = fullName.trim();
    final cleanNote = identityNote?.trim() ?? '';

    try {
      // Never send any role field in client metadata; backend trigger
      // assigns role = 'advisor' and status = 'PENDING' exclusively.
      final response = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: <String, dynamic>{
          'full_name': cleanName,
          if (cleanNote.isNotEmpty) 'identity_note': cleanNote,
        },
      );

      final user = response.user;
      if (user == null) {
        throw const AuthenticationException(
          'Pendaftaran gagal diproses oleh server autentikasi.',
        );
      }

      // Supabase returns obfuscated user with empty identities when email already exists.
      final identities = user.identities;
      if (identities != null && identities.isEmpty) {
        throw const ValidationException(
          'Email ini sudah terdaftar. Gunakan email lain atau masuk dengan akun yang sudah ada.',
          'EMAIL_ALREADY_REGISTERED',
        );
      }

      final hasSession = response.session != null;
      final isVerified = user.emailConfirmedAt != null;
      final requiresEmailVerification = !isVerified;

      return PaRegistrationResult(
        email: cleanEmail,
        requiresEmailVerification: requiresEmailVerification,
        hasActiveSession: hasSession,
        message: requiresEmailVerification
            ? 'Pendaftaran berhasil dikirim. Silakan verifikasi email Anda melalui tautan yang dikirim ke $cleanEmail, kemudian tunggu persetujuan Admin sebelum dapat mengakses data mahasiswa.'
            : 'Pendaftaran berhasil. Akun Dosen PA Anda berstatus menunggu persetujuan Admin.',
      );
    } on AuthException catch (e) {
      final lower = e.message.toLowerCase();
      if (lower.contains('already registered') ||
          lower.contains('already exists') ||
          lower.contains('user_already_exists')) {
        throw const ValidationException(
          'Email sudah terdaftar. Gunakan fitur masuk atau hubungi Admin.',
          'EMAIL_ALREADY_REGISTERED',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    await _client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
    );
  }

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) async {
    try {
      await _client.rpc(
        'advisor_resubmit_registration',
        params: <String, dynamic>{
          'p_full_name': fullName.trim(),
          'p_identity_note': identityNote?.trim(),
        },
      );
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const ServerException(
          'Layanan pengajuan ulang backend belum tersedia (menunggu migrasi FASE 4).',
          'BACKEND_PHASE4_REQUIRED',
        );
      }
      rethrow;
    }
  }

  Future<
    ({
      AdvisorApprovalStatus approvalStatus,
      String? rejectionReason,
      String? identityNote,
    })
  >
  _fetchAdvisorStateSafely(String userId) async {
    try {
      final row = await _client
          .from('advisors')
          .select('approval_status, rejection_reason, identity_note')
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) {
        return (
          approvalStatus: AdvisorApprovalStatus.unknown,
          rejectionReason: null,
          identityNote: null,
        );
      }
      return (
        approvalStatus: AdvisorApprovalStatus.fromDb(
          row['approval_status'] as String?,
        ),
        rejectionReason: row['rejection_reason'] as String?,
        identityNote: row['identity_note'] as String?,
      );
    } on PostgrestException {
      // Fail-closed until FASE 4 backend tables are deployed.
      return (
        approvalStatus: AdvisorApprovalStatus.unknown,
        rejectionReason: null,
        identityNote: null,
      );
    }
  }

  Future<Set<String>> _fetchAssignedRespondentIdsSafely(String userId) async {
    try {
      final rows = await _client
          .from('advisor_student_assignments')
          .select('respondent_id')
          .eq('advisor_id', userId)
          .eq('is_active', true);
      return rows
          .map((row) => row['respondent_id'])
          .whereType<String>()
          .toSet();
    } on PostgrestException {
      // Fail-closed until FASE 4 backend assignment table is deployed.
      return const <String>{};
    }
  }

  Future<({String? respondentId, bool isActive})> _fetchStudentAccountSafely(
    String userId,
  ) async {
    try {
      final row = await _client
          .from('student_accounts')
          .select('respondent_id, is_active')
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) {
        return (respondentId: null, isActive: false);
      }
      return (
        respondentId: row['respondent_id'] as String?,
        isActive: (row['is_active'] as bool?) ?? false,
      );
    } on PostgrestException {
      // Fail-closed until FASE 4 backend linking table is deployed.
      return (respondentId: null, isActive: false);
    }
  }
}
