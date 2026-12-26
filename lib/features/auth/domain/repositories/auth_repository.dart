import '../entities/advisor_profile.dart';
import '../entities/pa_registration_result.dart';

/// Domain contract for Advisight three-role authentication and PA onboarding.
abstract class AuthRepository {
  Stream<bool> watchAuthenticatedState();
  bool get isAuthenticated;
  String? get currentUserId;
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  });
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  });
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> signOut();
  Future<AdvisorProfile?> getCurrentAdvisorProfile();

  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  });

  Future<void> resendVerificationEmail({required String email});

  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  });

  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  });
}
