import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Execution environment separating development/testing access from production.
enum AppEnvironment {
  development('development', 'Mode Pengembangan'),
  production('production', 'Mode Produksi');

  const AppEnvironment(this.envValue, this.label);
  final String envValue;
  final String label;

  static AppEnvironment fromString(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'production' || normalized == 'prod') {
      return AppEnvironment.production;
    }
    return AppEnvironment.development;
  }
}

/// Compile-time environment configuration injected via `--dart-define` or `.env`.
class AppEnvironmentConfig {
  const AppEnvironmentConfig({required this.environment});

  factory AppEnvironmentConfig.fromEnvironment() {
    const rawEnv = String.fromEnvironment(
      'ADVISIGHT_ENV',
      defaultValue: 'development',
    );
    return AppEnvironmentConfig(environment: AppEnvironment.fromString(rawEnv));
  }

  final AppEnvironment environment;

  bool get isDevelopment => environment == AppEnvironment.development;
  bool get isProduction => environment == AppEnvironment.production;
}

final appEnvironmentConfigProvider = Provider<AppEnvironmentConfig>((ref) {
  return AppEnvironmentConfig.fromEnvironment();
});
