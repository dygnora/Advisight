import '../../../../core/constants/app_constants.dart';

/// Authenticated Academic Advisor (Dosen PA) profile entity.
///
/// Maps `public.profiles` without exposing backend-only terms (`admin` /
/// `interviewer`) in the primary PA user interface.
class AdvisorProfile {
  const AdvisorProfile({
    required this.id,
    required this.fullName,
    required this.backendRole,
    required this.createdAt,
    required this.updatedAt,
    this.email,
  });

  final String id;
  final String fullName;
  final AdvisorBackendRole backendRole;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? email;

  /// Always returns a Dosen PA-oriented role label for the UI.
  String get displayRoleLabel => backendRole.advisorDisplayLabel;

  /// Whether this profile belongs to an authorized Admin account in the
  /// current Admin-only release.
  bool get isAdmin => backendRole.isAllowedInAdminOnlyMode;
}
