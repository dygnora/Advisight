import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/domain/usecases/get_current_advisor_usecase.dart';
import 'package:advisight/features/auth/domain/usecases/sign_in_advisor_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository({required this.profileToReturn});

  final AdvisorProfile? profileToReturn;
  int signOutCallCount = 0;

  @override
  bool get isAuthenticated => profileToReturn != null;

  @override
  String? get currentUserId => profileToReturn?.id;

  @override
  Stream<bool> watchAuthenticatedState() =>
      Stream.value(profileToReturn != null);

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => profileToReturn;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => profileToReturn!;

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => profileToReturn!;

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {
    signOutCallCount++;
  }

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) => throw UnimplementedError();

  @override
  Future<void> resendVerificationEmail({required String email}) async {}

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) async {}

  @override
  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  }) => throw UnimplementedError();
}

void main() {
  final adminProfile = AdvisorProfile(
    id: 'admin-1',
    fullName: 'Dr. Admin Akademik',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'admin@kampus.ac.id',
  );

  final pendingAdvisorProfile = AdvisorProfile(
    id: 'adv-1',
    fullName: 'Calon PA Pending',
    role: AppUserRole.advisor,
    approvalStatus: AdvisorApprovalStatus.pending,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'pending@kampus.ac.id',
  );

  final studentProfile = AdvisorProfile(
    id: 'stu-1',
    fullName: 'Mahasiswa Uji',
    role: AppUserRole.student,
    linkedRespondentId: 'resp-1',
    isStudentAccountActive: true,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'mhs@kampus.ac.id',
  );

  final unsupportedProfile = AdvisorProfile(
    id: 'legacy-1',
    fullName: 'Akun Legacy',
    role: AppUserRole.unsupported,
    rawRole: 'interviewer',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'legacy@kampus.ac.id',
  );

  group('Multi-Role Auth UseCases & Guard', () {
    test('SignInAdvisorUseCase allows admin, advisor (status view), and student', () async {
      for (final profile in [adminProfile, pendingAdvisorProfile, studentProfile]) {
        final repo = _StubAuthRepository(profileToReturn: profile);
        final useCase = SignInAdvisorUseCase(repo);

        final result = await useCase(
          email: profile.email ?? 'test@kampus.ac.id',
          password: 'secret',
        );

        expect(result.id, profile.id);
        expect(repo.signOutCallCount, 0);
      }
    });

    test('SignInAdvisorUseCase rejects unsupported/legacy roles and signs out immediately', () async {
      final repo = _StubAuthRepository(profileToReturn: unsupportedProfile);
      final useCase = SignInAdvisorUseCase(repo);

      await expectLater(
        () => useCase(email: 'legacy@kampus.ac.id', password: 'secret'),
        throwsA(
          isA<AuthorizationFailure>().having(
            (f) => f.code,
            'code',
            AppConstants.unsupportedRoleForbiddenCode,
          ),
        ),
      );
      expect(repo.signOutCallCount, 1);
    });

    test('GetCurrentAdvisorUseCase rejects unsupported/legacy session and signs out', () async {
      final repo = _StubAuthRepository(profileToReturn: unsupportedProfile);
      final useCase = GetCurrentAdvisorUseCase(repo);

      await expectLater(
        () => useCase(),
        throwsA(
          isA<AuthorizationFailure>().having(
            (f) => f.code,
            'code',
            AppConstants.unsupportedRoleForbiddenCode,
          ),
        ),
      );
      expect(repo.signOutCallCount, 1);
    });

    test('GetCurrentAdvisorUseCase returns null when unauthenticated', () async {
      final repo = _StubAuthRepository(profileToReturn: null);
      final useCase = GetCurrentAdvisorUseCase(repo);

      expect(await useCase(), isNull);
      expect(repo.signOutCallCount, 0);
    });
  });
}
