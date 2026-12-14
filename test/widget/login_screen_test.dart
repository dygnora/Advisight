import 'dart:async';

import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/pages/login_screen.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.shouldFailSignIn = false});

  final bool shouldFailSignIn;
  final _controller = StreamController<bool>.broadcast();
  bool _signedIn = false;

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
      backendRole: AdvisorBackendRole.admin,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      email: email,
    );
  }

  @override
  Future<void> signOut() async {
    _signedIn = false;
    _controller.add(false);
  }
}

void main() {
  testWidgets(
    'LoginScreen renders PA-only form without student/NIM login and validates input',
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

      expect(find.text('Masuk Dosen Pembimbing Akademik'), findsOneWidget);
      expect(find.text(AppConstants.appTagline), findsOneWidget);
      expect(find.textContaining('NIM'), findsNothing);
      expect(find.textContaining('Registrasi'), findsNothing);
      expect(find.textContaining('Mahasiswa'), findsNothing);

      final submitButton = find.text('Masuk sebagai Dosen PA');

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
        find.widgetWithText(TextFormField, 'Email Dosen PA'),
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
    },
  );
}
