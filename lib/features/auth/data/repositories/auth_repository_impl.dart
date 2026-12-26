import '../../../../core/errors/error_mapper.dart';
import '../../domain/entities/advisor_profile.dart';
import '../../domain/entities/pa_registration_result.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remoteDataSource);

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Stream<bool> watchAuthenticatedState() {
    return _remoteDataSource.watchAuthenticatedState();
  }

  @override
  bool get isAuthenticated => _remoteDataSource.isAuthenticated;

  @override
  String? get currentUserId => _remoteDataSource.currentUserId;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final model = await _remoteDataSource.signIn(
        email: email,
        password: password,
      );
      return model.toEntity();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async {
    try {
      final model = await _remoteDataSource.signInStudentWithNim(
        nim: nim,
        password: password,
      );
      return model.toEntity();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      return await _remoteDataSource.changeStudentPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _remoteDataSource.signOut();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async {
    try {
      final model = await _remoteDataSource.fetchCurrentProfile();
      return model?.toEntity();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) async {
    try {
      return await _remoteDataSource.registerAdvisor(
        fullName: fullName,
        email: email,
        password: password,
        identityNote: identityNote,
      );
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    try {
      await _remoteDataSource.resendVerificationEmail(email: email);
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) async {
    try {
      await _remoteDataSource.resubmitAdvisorRegistration(
        fullName: fullName,
        identityNote: identityNote,
      );
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  }) async {
    try {
      final updated = await _remoteDataSource.updateProfileFullName(
        fullName: fullName,
      );
      return updated.toEntity();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }
}
