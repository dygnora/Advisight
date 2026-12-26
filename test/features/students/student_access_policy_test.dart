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
    id: 'admin-1',
    fullName: 'Admin Sistem',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'admin@kampus.ac.id',
  );

  final approvedAdvisor = AdvisorProfile(
    id: 'advisor-1',
    fullName: 'Dr. Budi Santoso',
    role: AppUserRole.advisor,
    isEmailVerified: true,
    approvalStatus: AdvisorApprovalStatus.approved,
    assignedRespondentIds: {'s2'},
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'budi@kampus.ac.id',
  );

  final pendingAdvisor = approvedAdvisor.copyWith(
    approvalStatus: AdvisorApprovalStatus.pending,
  );
  final rejectedAdvisor = approvedAdvisor.copyWith(
    approvalStatus: AdvisorApprovalStatus.rejected,
  );
  final suspendedAdvisor = approvedAdvisor.copyWith(
    approvalStatus: AdvisorApprovalStatus.suspended,
  );
  final unverifiedEmailApprovedAdvisor = approvedAdvisor.copyWith(
    isEmailVerified: false,
  );

  final activeStudent = AdvisorProfile(
    id: 'stu-1',
    fullName: 'Aulia Putri',
    role: AppUserRole.student,
    linkedRespondentId: 's1',
    isStudentAccountActive: true,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'aulia@kampus.ac.id',
  );

  final unlinkedStudent = activeStudent.copyWith(
    isStudentAccountActive: false,
  );

  final unsupported = AdvisorProfile(
    id: 'legacy-1',
    fullName: 'Akun Legacy',
    role: AppUserRole.unsupported,
    rawRole: 'interviewer',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'legacy@kampus.ac.id',
  );

  group('RoleBasedStudentAccessPolicy', () {
    test('Admin receives full dataset in both dev and production', () async {
      for (final env in [AppEnvironment.development, AppEnvironment.production]) {
        final policy = RoleBasedStudentAccessPolicy(
          AppEnvironmentConfig(environment: env),
        );

        final result = await policy.apply<String>(
          advisor: admin,
          records: const ['s1', 's2'],
          respondentIdSelector: (s) => s,
        );

        expect(result.isAdvisorScoped, isFalse);
        expect(result.accessMode, StudentAccessMode.adminFull);
        expect(result.records, equals(['s1', 's2']));
      }
    });

    test('Approved & verified PA receives only actively assigned students', () async {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      final result = await policy.apply<String>(
        advisor: approvedAdvisor,
        records: const ['s1', 's2', 's3'],
        respondentIdSelector: (s) => s,
      );

      expect(result.isAdvisorScoped, isTrue);
      expect(result.accessMode, StudentAccessMode.advisorAssigned);
      expect(result.records, equals(['s2']));
    });

    test('Admin-approved PA is authorized even when email is not confirmed', () {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      expect(
        () => policy.ensureAuthorized(unverifiedEmailApprovedAdvisor),
        returnsNormally,
      );
    });

    test('Pending, rejected, and suspended PAs are blocked fail-closed', () {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      expect(
        () => policy.ensureAuthorized(pendingAdvisor),
        throwsA(
          isA<AuthorizationException>().having(
            (e) => e.code,
            'code',
            AppConstants.advisorPendingApprovalCode,
          ),
        ),
      );
      expect(
        () => policy.ensureAuthorized(rejectedAdvisor),
        throwsA(
          isA<AuthorizationException>().having(
            (e) => e.code,
            'code',
            AppConstants.advisorRejectedCode,
          ),
        ),
      );
      expect(
        () => policy.ensureAuthorized(suspendedAdvisor),
        throwsA(
          isA<AuthorizationException>().having(
            (e) => e.code,
            'code',
            AppConstants.advisorSuspendedCode,
          ),
        ),
      );
    });

    test('Active linked student receives strictly their own 1:1 record only', () async {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.production),
      );

      final result = await policy.apply<String>(
        advisor: activeStudent,
        records: const ['s1', 's2', 's3'],
        respondentIdSelector: (s) => s,
      );

      expect(result.isAdvisorScoped, isTrue);
      expect(result.accessMode, StudentAccessMode.studentSelf);
      expect(result.records, equals(['s1']));
    });

    test('Unlinked or inactive student is blocked fail-closed', () {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      expect(
        () => policy.ensureAuthorized(unlinkedStudent),
        throwsA(
          isA<AuthorizationException>().having(
            (e) => e.code,
            'code',
            AppConstants.studentUnlinkedCode,
          ),
        ),
      );
    });

    test('Unsupported or legacy interviewer role is blocked fail-closed', () {
      const policy = RoleBasedStudentAccessPolicy(
        AppEnvironmentConfig(environment: AppEnvironment.development),
      );

      expect(
        () => policy.ensureAuthorized(unsupported),
        throwsA(
          isA<AuthorizationException>().having(
            (e) => e.code,
            'code',
            AppConstants.unsupportedRoleForbiddenCode,
          ),
        ),
      );
    });

    test('studentAccessPolicyProvider always provides RoleBasedStudentAccessPolicy', () {
      for (final env in [AppEnvironment.development, AppEnvironment.production]) {
        final container = ProviderContainer(
          overrides: [
            appEnvironmentConfigProvider.overrideWithValue(
              AppEnvironmentConfig(environment: env),
            ),
          ],
        );
        addTearDown(container.dispose);
        expect(
          container.read(studentAccessPolicyProvider),
          isA<RoleBasedStudentAccessPolicy>(),
        );
      }
    });
  });
}
