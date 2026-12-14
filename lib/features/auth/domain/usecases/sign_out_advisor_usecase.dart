import '../repositories/auth_repository.dart';

class SignOutAdvisorUseCase {
  const SignOutAdvisorUseCase(this._repository);

  final AuthRepository _repository;

  Future<void> call() => _repository.signOut();
}
