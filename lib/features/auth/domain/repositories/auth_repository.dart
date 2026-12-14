import '../entities/advisor_profile.dart';

/// Domain contract for Academic Advisor (Dosen PA) authentication.
abstract class AuthRepository {
  Stream<bool> watchAuthenticatedState();
  bool get isAuthenticated;
  String? get currentUserId;
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  });
  Future<void> signOut();
  Future<AdvisorProfile?> getCurrentAdvisorProfile();
}
