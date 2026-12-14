import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';

class GetCurrentAdvisorUseCase {
  const GetCurrentAdvisorUseCase(this._repository);

  final AuthRepository _repository;

  Future<AdvisorProfile?> call() => _repository.getCurrentAdvisorProfile();
}
