import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';
import 'auth_access_guard.dart';

class GetCurrentAdvisorUseCase {
  const GetCurrentAdvisorUseCase(this._repository);

  final AuthRepository _repository;

  Future<AdvisorProfile?> call() async {
    final profile = await _repository.getCurrentAdvisorProfile();
    if (profile == null) return null;
    return ensureSupportedAdvisightProfile(
      profile: profile,
      repository: _repository,
    );
  }
}
