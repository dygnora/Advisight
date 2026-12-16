import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';
import 'admin_only_auth_guard.dart';

class SignInAdvisorUseCase {
  const SignInAdvisorUseCase(this._repository);

  final AuthRepository _repository;

  Future<AdvisorProfile> call({
    required String email,
    required String password,
  }) async {
    final profile = await _repository.signIn(email: email, password: password);
    return ensureAdminOnlyProfile(profile: profile, repository: _repository);
  }
}
