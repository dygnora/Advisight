import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/app_exception.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/students/data/policies/student_access_policy_impl.dart';
import 'package:advisight/features/students/domain/policies/student_access_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final admin = AdvisorProfile(
    id: 'advisor-1',
    fullName: 'Dr. Budi Santoso',
    backendRole: AdvisorBackendRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'budi@kampus.ac.id',
  );

  final interviewer = AdvisorProfile(
    id: 'int-1',
    fullName: 'Petugas Survei',
    backendRole: AdvisorBackendRole.interviewer,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'survei@kampus.ac.id',
  );

  group('StudentAccessPolicy', () {
    test('DevelopmentAllStudentsPolicy works in development for admin and marks unscoped', () async {
      const policy = DevelopmentAllStudentsPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      final result = await policy.apply<String>(
        advisor: admin,
        records: const ['s1', 's2'],
        respondentIdSelector: (s) => s,
      );

      expect(result.isAdvisorScoped, isFalse);
      expect(result.accessMode, StudentAccessMode.developmentUnscoped);
      expect(result.records, equals(['s1', 's2']));
    });

    test(
      'DevelopmentAllStudentsPolicy rejects interviewer in Admin-only mode',
      () {
        const policy = DevelopmentAllStudentsPolicy(
          AppEnvironmentConfig(environment: AppEnvironment.development),
        );

        expect(
          () => policy.ensureAuthorized(interviewer),
          throwsA(
            isA<AuthorizationException>().having(
              (e) => e.code,
              'code',
              AppConstants.interviewerRoleForbiddenCode,
            ),
          ),
        );
      },
    );

    test(
      'DevelopmentAllStudentsPolicy refuses execution in production',
      () async {
        const policy = DevelopmentAllStudentsPolicy(
          AppEnvironmentConfig(environment: AppEnvironment.production),
        );

        expect(
          () => policy.ensureAuthorized(admin),
          throwsA(isA<AuthorizationException>()),
        );
      },
    );

    test('FailClosedProductionPolicy always blocks access', () async {
      const policy = FailClosedProductionPolicy();

      expect(policy.isAdvisorScoped, isFalse);
      expect(
        () => policy.ensureAuthorized(admin),
        throwsA(isA<AuthorizationException>()),
      );
      expect(
        () => policy.apply<String>(
          advisor: admin,
          records: const ['s1'],
          respondentIdSelector: (s) => s,
        ),
        throwsA(isA<AuthorizationException>()),
      );
    });

    test(
      'studentAccessPolicyProvider switches policy by AppEnvironmentConfig',
      () {
        final devContainer = ProviderContainer(
          overrides: [
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
            ),
          ],
        );
        addTearDown(devContainer.dispose);
        expect(
          devContainer.read(studentAccessPolicyProvider),
          isA<DevelopmentAllStudentsPolicy>(),
        );

        final prodContainer = ProviderContainer(
          overrides: [
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.production,
              ),
            ),
          ],
        );
        addTearDown(prodContainer.dispose);
        expect(
          prodContainer.read(studentAccessPolicyProvider),
          isA<FailClosedProductionPolicy>(),
        );
      },
    );
  });
}
