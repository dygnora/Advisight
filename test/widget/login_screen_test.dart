import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/pages/login_screen.dart';
import 'package:advisight/features/auth/presentation/pages/pa_registration_screen.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.shouldFailSignIn = false});

  final bool shouldFailSignIn;
  final _controller = StreamController<bool>.broadcast();
  bool _signedIn = false;
  String? lastNimSubmitted;
  String? lastPasswordSubmitted;

  @override
  bool get isAuthenticated => _signedIn;

  @override
  String? get currentUserId => _signedIn ? 'advisor-1' : null;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => null;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (shouldFailSignIn) {
      throw const AuthenticationFailure('Email atau kata sandi tidak sesuai.');
    }
    _signedIn = true;
    _controller.add(true);
    return AdvisorProfile(
      id: 'advisor-1',
      fullName: 'Dr. Budi Santoso',
      role: AppUserRole.admin,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      email: email,
    );
  }

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async {
    lastNimSubmitted = nim.trim();
    lastPasswordSubmitted = password;
    if (shouldFailSignIn) {
      throw const AuthenticationFailure('NIM atau kata sandi tidak valid.');
    }
    _signedIn = true;
    _controller.add(true);
    return AdvisorProfile(
      id: 'stu-user-1',
      fullName: 'Mahasiswa Uji NIM',
      role: AppUserRole.student,
      linkedRespondentId: 'resp-1',
      isStudentAccountActive: true,
      loginNim: nim.trim(),
      initialPasswordChangeRecommended: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
  }

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {
    _signedIn = false;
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
}

void main() {
  testWidgets(
    'LoginScreen renders three-role sign-in form without NIM lookup and provides PA registration navigation',
    (tester) async {
      final fakeRepo = _FakeAuthRepository(shouldFailSignIn: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeRepo),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Masuk ke Advisight'), findsOneWidget);
      expect(find.text(AppConstants.appTagline), findsOneWidget);
      expect(find.text('Email Akun'), findsOneWidget);
      expect(find.text('Daftar sebagai Dosen PA'), findsOneWidget);

      final submitButton = find.text('Masuk');

      // Trigger validation with empty fields
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pump();
      expect(find.text('Email wajib diisi'), findsOneWidget);
      expect(find.text('Kata sandi wajib diisi'), findsOneWidget);

      // Toggle password visibility
      await tester.ensureVisible(find.byIcon(Icons.visibility_outlined));
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      // Fill valid email & password and verify error mapping
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Akun'),
        'dosen@kampus.ac.id',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kata Sandi'),
        'secret123',
      );
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Email atau kata sandi tidak sesuai.'), findsOneWidget);

      // Navigate to PA registration screen
      final regButton = find.text('Daftar sebagai Dosen PA');
      await tester.ensureVisible(regButton);
      await tester.tap(regButton);
      await tester.pumpAndSettle();
      expect(find.byType(PaRegistrationScreen), findsOneWidget);
    },
  );

  testWidgets(
    'LoginScreen switches to Mahasiswa (NIM) mode and preserves leading zeros in NIM credentials',
    (tester) async {
      final fakeRepo = _FakeAuthRepository(shouldFailSignIn: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeRepo),
            appEnvironmentConfigProvider.overrideWithValue(
              const AppEnvironmentConfig(
                environment: AppEnvironment.development,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Mahasiswa (NIM)'));
      await tester.pumpAndSettle();

      expect(find.text('NIM Mahasiswa'), findsOneWidget);
      expect(find.text('Daftar sebagai Dosen PA'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'NIM Mahasiswa'),
        '012416001',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kata Sandi'),
        '012416001',
      );
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastNimSubmitted, '012416001');
      expect(fakeRepo.lastPasswordSubmitted, '012416001');
    },
  );
}
