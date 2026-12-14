import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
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
  Future<void> signOut() async {
    _controller.add(false);
  }
}

void main() {
  final sampleAdvisor = AdvisorProfile(
    id: 'advisor-1',
    fullName: 'Dr. Anisa Rahmawati',
    backendRole: AdvisorBackendRole.admin,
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
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text(AppConstants.appTagline), findsOneWidget);
    expect(find.text('Intelligent Academic Advising System'), findsOneWidget);
  });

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
        find.text('Mode Pengembangan (Opsi B — Pengujian)'),
        findsAtLeastNWidgets(1),
      );
    },
  );

  testWidgets(
    'StudentListScreen fails closed in production when AssignedAdvisorPolicy is absent',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _SignedInFakeAuthRepository(sampleAdvisor),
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

      await tester.tap(find.text('Mahasiswa'));
      await tester.pumpAndSettle();

      expect(find.text('Akses Data Mahasiswa Diblokir'), findsOneWidget);
      expect(find.text('Mode Produksi Diblokir (Fail-Closed)'), findsOneWidget);
    },
  );
}
