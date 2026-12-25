/// Outcome of a Dosen PA self-registration request via Supabase Auth.
class PaRegistrationResult {
  const PaRegistrationResult({
    required this.email,
    required this.requiresEmailVerification,
    required this.message,
    this.hasActiveSession = false,
  });

  final String email;
  final bool requiresEmailVerification;
  final String message;
  final bool hasActiveSession;
}
