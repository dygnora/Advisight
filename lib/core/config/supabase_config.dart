/// Supabase client configuration injected via `--dart-define` or
/// `--dart-define-from-file=.env`.
///
/// Only the public project URL and anon key may ever be provided here.
/// Never embed a Supabase Service Role Key in the Flutter client.
class SupabaseConfig {
  const SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
