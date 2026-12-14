import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/supabase_config.dart';
import 'core/network/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  String? initError;
  if (SupabaseConfig.isConfigured) {
    try {
      await SupabaseService.initialize();
    } catch (e) {
      initError = e.toString();
    }
  } else {
    initError =
        'SUPABASE_URL dan SUPABASE_ANON_KEY belum dikonfigurasi.\n'
        'Salin .env.example menjadi .env lalu jalankan:\n'
        'flutter run --dart-define-from-file=.env';
  }

  runApp(ProviderScope(child: AdvisightApp(initError: initError)));
}
