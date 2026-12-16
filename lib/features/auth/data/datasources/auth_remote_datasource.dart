import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../models/advisor_profile_model.dart';

/// Supabase remote data source for Dosen PA authentication and profile lookup.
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
        'Akun ini belum terdaftar pada profil Dosen Pembimbing Akademik.',
        'PROFILE_NOT_FOUND',
      );
    }

    return profile;
  }

  Future<void> _ensureAllowedAdminOnlyProfile(
    AdvisorProfileModel profile,
  ) async {
    if (!profile.backendRole.isAllowedInAdminOnlyMode) {
      try {
        await _client.auth.signOut();
      } catch (_) {
        // Ignore signOut transport errors; fail-closed exception still fires.
      }
      throw const AuthorizationException(
        AppConstants.interviewerRoleRejectedMessage,
        AppConstants.interviewerRoleForbiddenCode,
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
    final profile = AdvisorProfileModel.fromJson(data, email: user.email);
    await _ensureAllowedAdminOnlyProfile(profile);
    return profile;
  }
}
