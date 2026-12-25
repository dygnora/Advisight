import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failure.dart';
import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';

/// Shared fail-closed authentication guard enforcing Advisight's official
/// three-role policy (`admin`, `advisor`, `student`).
///
/// Any legacy or unrecognized role (such as `interviewer` or unknown values)
/// signs out immediately and throws [AuthorizationFailure]. Pending, rejected,
/// suspended, or unverified PA accounts remain signed in so AuthGate can show
/// their explicit registration status view without granting data access.
Future<AdvisorProfile> ensureSupportedAdvisightProfile({
  required AdvisorProfile profile,
  required AuthRepository repository,
}) async {
  if (profile.isUnsupportedRole) {
    try {
      await repository.signOut();
    } catch (_) {
      // Fail closed even if network signOut encounters a transport error.
    }
    throw const AuthorizationFailure(
      AppConstants.unsupportedRoleRejectedMessage,
      AppConstants.unsupportedRoleForbiddenCode,
    );
  }
  return profile;
}
