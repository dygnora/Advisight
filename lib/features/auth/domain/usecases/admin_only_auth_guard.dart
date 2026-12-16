import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failure.dart';
import '../entities/advisor_profile.dart';
import '../repositories/auth_repository.dart';

/// Shared application-layer guard enforcing Admin-only access in Advisight.
///
/// Rejects `interviewer` (and any non-admin role) by terminating the client
/// session and raising [AuthorizationFailure]. Note that this is a Flutter-side
/// control and does not replace backend RLS hardening.
Future<AdvisorProfile> ensureAdminOnlyProfile({
  required AdvisorProfile profile,
  required AuthRepository repository,
}) async {
  if (!profile.isAdmin) {
    try {
      await repository.signOut();
    } catch (_) {
      // Preserve fail-closed authorization failure even if signOut errors.
    }
    throw const AuthorizationFailure(
      AppConstants.interviewerRoleRejectedMessage,
      AppConstants.interviewerRoleForbiddenCode,
    );
  }
  return profile;
}
