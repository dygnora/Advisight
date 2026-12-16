import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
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
  Future<void> signOut() async {
    signOutCallCount++;
  }
}

void main() {
  final adminProfile = AdvisorProfile(
    id: 'admin-1',
    fullName: 'Dr. Admin Akademik',
    backendRole: AdvisorBackendRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'admin@kampus.ac.id',
  );

  final interviewerProfile = AdvisorProfile(
    id: 'int-1',
    fullName: 'Staf Pewawancara',
    backendRole: AdvisorBackendRole.interviewer,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'interviewer@kampus.ac.id',
  );

  group('Admin-Only Auth UseCases', () {
    test('SignInAdvisorUseCase allows admin accounts cleanly', () async {
      final repo = _StubAuthRepository(profileToReturn: adminProfile);
      final useCase = SignInAdvisorUseCase(repo);

      final result = await useCase(
        email: 'admin@kampus.ac.id',
        password: 'secret',
      );

      expect(result.isAdmin, isTrue);
      expect(repo.signOutCallCount, 0);
    });

    test('SignInAdvisorUseCase rejects interviewer accounts and signs out immediately', () async {
      final repo = _StubAuthRepository(profileToReturn: interviewerProfile);
      final useCase = SignInAdvisorUseCase(repo);

      await expectLater(
        () => useCase(email: 'interviewer@kampus.ac.id', password: 'secret'),
        throwsA(
          isA<AuthorizationFailure>().having(
            (f) => f.code,
            'code',
            AppConstants.interviewerRoleForbiddenCode,
          ),
        ),
      );
      expect(repo.signOutCallCount, 1);
    });

    test(
      'GetCurrentAdvisorUseCase rejects interviewer session and signs out',
      () async {
        final repo = _StubAuthRepository(profileToReturn: interviewerProfile);
        final useCase = GetCurrentAdvisorUseCase(repo);

        await expectLater(
          () => useCase(),
          throwsA(
            isA<AuthorizationFailure>().having(
              (f) => f.code,
              'code',
              AppConstants.interviewerRoleForbiddenCode,
            ),
          ),
        );
        expect(repo.signOutCallCount, 1);
      },
    );

    test(
      'GetCurrentAdvisorUseCase returns null when unauthenticated',
      () async {
        final repo = _StubAuthRepository(profileToReturn: null);
        final useCase = GetCurrentAdvisorUseCase(repo);

        expect(await useCase(), isNull);
        expect(repo.signOutCallCount, 0);
      },
    );
  });
}
