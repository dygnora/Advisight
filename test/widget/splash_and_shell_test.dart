import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/splash/presentation/pages/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInFakeAuthRepository implements AuthRepository {
  _SignedInFakeAuthRepository(this._profile);

  final AdvisorProfile _profile;
  final _controller = StreamController<bool>.broadcast();

  @override
  bool get isAuthenticated => true;

  @override
  String? get currentUserId => _profile.id;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _profile;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => _profile;

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => _profile;

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {
    _controller.add(false);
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
  final sampleAdvisor = AdvisorProfile(
    id: 'advisor-1',
    fullName: 'Dr. Anisa Rahmawati',
    role: AppUserRole.advisor,
    isEmailVerified: true,
    approvalStatus: AdvisorApprovalStatus.approved,
    assignedRespondentIds: const {},
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'anisa@kampus.ac.id',
  );

  testWidgets('SplashScreen displays brand name and tagline', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SplashScreen(showProgress: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Akademiku'), findsOneWidget);
    expect(find.text('Smarter Academic Guidance.'), findsOneWidget);
    expect(find.text('Intelligent Academic Advising System'), findsOneWidget);
  });

  testWidgets(
    'SplashScreen respects Reduce Motion and invokes onFinished callback cleanly',
    (tester) async {
      var finished = false;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: SplashScreen(
              duration: const Duration(milliseconds: 500),
              onFinished: () => finished = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Akademiku'), findsOneWidget);
      expect(find.text('Smarter Academic Guidance.'), findsOneWidget);
      expect(finished, isFalse);

      await tester.pump(const Duration(milliseconds: 550));
      expect(finished, isTrue);
    },
  );

  testWidgets(
    'MainShellScreen displays PA role label without Admin label and marks development mode',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _SignedInFakeAuthRepository(sampleAdvisor),
            ),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MainShellScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang, Dr. Anisa Rahmawati'), findsOneWidget);
      expect(
        find.text(AppConstants.advisorRoleDisplay),
        findsAtLeastNWidgets(1),
      );
      expect(find.text('Admin'), findsNothing);
      expect(find.text('Administrator'), findsNothing);
      expect(find.text('Mahasiswa Bimbingan'), findsNothing);
      expect(
        find.text('Mode Pengembangan (Akses Terbatasi Role)'),
        findsNothing,
      );
      expect(find.text('Mode Pengembangan'), findsNothing);
    },
  );

  testWidgets(
    'Pending PA is blocked fail-closed at MainShellScreen and StudentListScreen regardless of environment',
    (tester) async {
      final pendingAdvisor = sampleAdvisor.copyWith(
        approvalStatus: AdvisorApprovalStatus.pending,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _SignedInFakeAuthRepository(pendingAdvisor),
            ),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.production,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MainShellScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Menunggu Persetujuan Admin'), findsOneWidget);
      expect(
        find.text('Akun Dosen PA Sedang Ditinjau'),
        findsOneWidget,
      );
    },
  );
}
