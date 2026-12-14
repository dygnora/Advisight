import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../errors/app_exception.dart';

/// Initializes and exposes the shared Supabase client instance.
class SupabaseService {
  const SupabaseService._();

  static Future<void> initialize() async {
    if (!SupabaseConfig.isConfigured) {
      throw const ConfigurationException(
        'SUPABASE_URL dan SUPABASE_ANON_KEY belum dikonfigurasi. '
            'Salin .env.example menjadi .env lalu jalankan aplikasi dengan '
            '--dart-define-from-file=.env',
        'SUPABASE_NOT_CONFIGURED',
      );
    }

    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return SupabaseService.client;
});
