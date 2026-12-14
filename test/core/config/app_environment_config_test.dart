import 'package:advisight/core/config/app_environment_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppEnvironmentConfig', () {
    test('parses production and development strings properly', () {
      expect(
        AppEnvironment.fromString('production'),
        AppEnvironment.production,
      );
      expect(AppEnvironment.fromString('PROD'), AppEnvironment.production);
      expect(
        AppEnvironment.fromString('development'),
        AppEnvironment.development,
      );
      expect(AppEnvironment.fromString(''), AppEnvironment.development);
    });

    test('exposes isDevelopment and isProduction flags accurately', () {
      const dev = AppEnvironmentConfig(environment: AppEnvironment.development);
      const prod = AppEnvironmentConfig(environment: AppEnvironment.production);

      expect(dev.isDevelopment, isTrue);
      expect(dev.isProduction, isFalse);
      expect(prod.isDevelopment, isFalse);
      expect(prod.isProduction, isTrue);
    });
  });
}
