import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';

class SignInAdvisorUseCase {
  const SignInAdvisorUseCase(this._repository);

  final AuthRepository _repository;

  Future<AdvisorProfile> call({
    required String email,
    required String password,
  }) {
    return _repository.signIn(email: email, password: password);
  }
}
