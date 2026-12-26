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
  Future<AdvisorProfileModel> signInStudentWithNim({
    required String nim,
    required String password,
  });
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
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
  Future<AdvisorProfileModel> updateProfileFullName({
    required String fullName,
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
        'Akun ini belum terdaftar pada profil Akademiku.',
        'PROFILE_NOT_FOUND',
      );
    }

    return profile;
  }

  @override
  Future<AdvisorProfileModel> signInStudentWithNim({
    required String nim,
    required String password,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'student-nim-login',
        body: <String, dynamic>{
          'nim': nim.trim(),
          'password': password,
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'NIM atau kata sandi tidak valid.';
        if (response.status == 403) {
          throw AuthorizationException(msg, 'STUDENT_ACCOUNT_DISABLED');
        }
        throw AuthenticationException(msg, 'INVALID_NIM_CREDENTIALS');
      }

      if (data is! Map) {
        throw const AuthenticationException(
          'Respons autentikasi NIM tidak valid.',
        );
      }

      final refreshToken = data['refresh_token'] as String?;
      final accessToken = data['access_token'] as String?;
      if (refreshToken == null || refreshToken.isEmpty) {
        throw const AuthenticationException(
          'Sesi Supabase tidak tersedia setelah verifikasi NIM.',
        );
      }

      await _client.auth.setSession(
        refreshToken,
        accessToken:
            accessToken != null && accessToken.isNotEmpty ? accessToken : null,
      );
      final profile = await fetchCurrentProfile();
      if (profile == null) {
        await _client.auth.signOut();
        throw const AuthorizationException(
          'Profil mahasiswa tidak ditemukan atau belum aktif.',
          'PROFILE_NOT_FOUND',
        );
      }
      return profile;
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'NIM atau kata sandi tidak valid.');
      if (e.status == 403) {
        throw AuthorizationException(msg, 'STUDENT_ACCOUNT_DISABLED');
      }
      throw AuthenticationException(msg, 'INVALID_NIM_CREDENTIALS');
    }
  }

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _client.functions.invoke(
        'student-change-password',
        body: <String, dynamic>{
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Gagal memperbarui kata sandi.';
        throw ServerException(msg, 'CHANGE_PASSWORD_FAILED');
      }

      if (data is Map && data['password_changed_at'] is String) {
        return DateTime.tryParse(data['password_changed_at'] as String) ??
            DateTime.now();
      }
      return DateTime.now();
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'Gagal memperbarui kata sandi.');
      if (e.status == 401) {
        throw AuthenticationException(msg, 'CURRENT_PASSWORD_INVALID');
      }
      throw ServerException(msg, 'CHANGE_PASSWORD_FAILED');
    }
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
    String? loginNim;
    var initialPasswordChangeRecommended = false;
    DateTime? passwordChangedAt;

    if (role == AppUserRole.advisor) {
      final advisorState = await _fetchAdvisorStateSafely(user.id);
      approvalStatus = advisorState.approvalStatus;
      rejectionReason = advisorState.rejectionReason;
      identityNote = advisorState.identityNote;
      assignedRespondentIds =
          approvalStatus == AdvisorApprovalStatus.approved
          ? await _fetchAssignedRespondentIdsSafely(user.id)
          : const <String>{};
    } else if (role == AppUserRole.student) {
      final studentState = await _fetchStudentAccountSafely(user.id);
      linkedRespondentId = studentState.respondentId;
      isStudentAccountActive = studentState.isActive;
      loginNim = studentState.loginNim;
      initialPasswordChangeRecommended =
          studentState.initialPasswordChangeRecommended;
      passwordChangedAt = studentState.passwordChangedAt;
    }

    final profile = AdvisorProfileModel.fromJson(
      data,
      // Jangan tampilkan internal auth email mahasiswa ke UI.
      email: role == AppUserRole.student ? null : user.email,
      isEmailVerified: isEmailVerified,
      approvalStatus: approvalStatus,
      rejectionReason: rejectionReason,
      identityNote: identityNote,
      assignedRespondentIds: assignedRespondentIds,
      linkedRespondentId: linkedRespondentId,
      isStudentAccountActive: isStudentAccountActive,
      loginNim: loginNim,
      initialPasswordChangeRecommended: initialPasswordChangeRecommended,
      passwordChangedAt: passwordChangedAt,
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
    final cleanNidn = identityNote?.trim() ?? '';

    try {
      // Registrasi PA dilakukan via Edge Function agar akun langsung menunggu
      // verifikasi dan persetujuan Admin tanpa membutuhkan kode aktivasi email.
      final response = await _client.functions.invoke(
        'register-advisor',
        body: <String, dynamic>{
          'full_name': cleanName,
          'email': cleanEmail,
          'password': password,
          'nidn': cleanNidn,
        },
      );

      final data = response.data;
      if (response.status >= 400) {
        final msg = data is Map && data['error'] != null
            ? data['error'].toString()
            : 'Pendaftaran gagal diproses oleh server autentikasi.';
        if (response.status == 409) {
          throw ValidationException(msg, 'EMAIL_ALREADY_REGISTERED');
        }
        if (response.status == 400 || response.status == 422) {
          throw ValidationException(msg, 'VALIDATION_ERROR');
        }
        if (response.status == 429) {
          throw AuthenticationException(msg, 'RATE_LIMITED');
        }
        throw ServerException(msg, 'PA_REGISTRATION_FAILED');
      }

      final message = data is Map && data['message'] is String
          ? data['message'] as String
          : 'Pendaftaran berhasil dikirim. Akun Dosen PA Anda menunggu verifikasi dan persetujuan Admin.';

      return PaRegistrationResult(
        email: cleanEmail,
        requiresEmailVerification: false,
        hasActiveSession: false,
        message: message,
      );
    } on FunctionException catch (e) {
      final details = e.details;
      final msg = details is Map && details['error'] != null
          ? details['error'].toString()
          : (e.reasonPhrase ?? 'Pendaftaran gagal diproses oleh server.');
      if (e.status == 409) {
        throw ValidationException(msg, 'EMAIL_ALREADY_REGISTERED');
      }
      if (e.status == 400 || e.status == 422) {
        throw ValidationException(msg, 'VALIDATION_ERROR');
      }
      if (e.status == 429) {
        throw AuthenticationException(msg, 'RATE_LIMITED');
      }
      throw ServerException(msg, 'PA_REGISTRATION_FAILED');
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

  @override
  Future<AdvisorProfileModel> updateProfileFullName({
    required String fullName,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthenticationException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final current = await fetchCurrentProfile();
    if (current == null ||
        (current.role != AppUserRole.admin &&
            current.role != AppUserRole.advisor)) {
      throw const AuthorizationException(
        'Hanya akun Admin dan Dosen PA yang dapat mengubah nama profil.',
        'PROFILE_EDIT_FORBIDDEN',
      );
    }

    final cleanName = fullName.trim();
    if (cleanName.length < 3 || cleanName.length > 120) {
      throw const ValidationException(
        'Nama lengkap harus terdiri dari 3–120 karakter.',
      );
    }

    await _client
        .from('profiles')
        .update({'full_name': cleanName})
        .eq('id', user.id);

    try {
      await _client.auth.updateUser(
        UserAttributes(data: <String, dynamic>{'full_name': cleanName}),
      );
    } catch (_) {
      // Metadata Auth bersifat pelengkap; public.profiles adalah sumber utama.
    }

    final refreshed = await fetchCurrentProfile();
    if (refreshed == null) {
      throw const ServerException(
        'Profil tidak ditemukan setelah pembaruan nama.',
      );
    }
    return refreshed;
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

  Future<
    ({
      String? respondentId,
      bool isActive,
      String? loginNim,
      bool initialPasswordChangeRecommended,
      DateTime? passwordChangedAt,
    })
  >
  _fetchStudentAccountSafely(String userId) async {
    try {
      final row = await _client
          .from('student_accounts')
          .select(
            'respondent_id, is_active, login_nim, initial_password_change_recommended, password_changed_at',
          )
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) {
        return (
          respondentId: null,
          isActive: false,
          loginNim: null,
          initialPasswordChangeRecommended: false,
          passwordChangedAt: null,
        );
      }
      final changedAtRaw = row['password_changed_at'] as String?;
      return (
        respondentId: row['respondent_id'] as String?,
        isActive: (row['is_active'] as bool?) ?? false,
        loginNim: row['login_nim'] as String?,
        initialPasswordChangeRecommended:
            (row['initial_password_change_recommended'] as bool?) ?? true,
        passwordChangedAt: changedAtRaw != null
            ? DateTime.tryParse(changedAtRaw)
            : null,
      );
    } on PostgrestException {
      // Fail-closed until backend student_accounts columns are deployed.
      return (
        respondentId: null,
        isActive: false,
        loginNim: null,
        initialPasswordChangeRecommended: false,
        passwordChangedAt: null,
      );
    }
  }
}
