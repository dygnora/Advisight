import 'dart:async';

import 'package:advisight/core/security/login_timeout_provider.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/core/widgets/login_timeout_settings_card.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TimeoutTestAuthRepository implements AuthRepository {
  _TimeoutTestAuthRepository({this.authenticated = true});

  bool authenticated;
  int signOutCalls = 0;
  final _controller = StreamController<bool>.broadcast();

  @override
  bool get isAuthenticated => authenticated;

  @override
  String? get currentUserId => authenticated ? 'user-1' : null;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    authenticated = false;
    _controller.add(false);
  }

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => null;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) => throw UnimplementedError();

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) => throw UnimplementedError();

  @override
  Future<void> resendVerificationEmail({required String email}) =>
      throw UnimplementedError();

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) => throw UnimplementedError();

  @override
  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  }) => throw UnimplementedError();

  void dispose() => _controller.close();
}

void main() {
  group('LoginTimeoutController', () {
    test(
      'auto-logs out when closed/backgrounded >= 30m and stays logged in when < 30m',
      () async {
        SharedPreferences.setMockInitialValues({});
        final fakeAuth = _TimeoutTestAuthRepository(authenticated: true);
        var now = DateTime.utc(2026, 12, 26, 10, 0, 0);

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            appClockProvider.overrideWithValue(() => now),
          ],
        );
        addTearDown(() {
          container.dispose();
          fakeAuth.dispose();
        });

        final ctrl = container.read(loginTimeoutProvider.notifier);
        await ctrl.initializeAndCheckStartup();
        expect(container.read(loginTimeoutProvider).enabled, isTrue);
        expect(container.read(loginTimeoutProvider).timeoutMinutes, 30);

        // Background at 10:00, resume at 10:25 (< 30m) -> remains signed in
        await ctrl.handleAppLifecycleChange(AppLifecycleState.paused);
        now = now.add(const Duration(minutes: 25));
        await ctrl.handleAppLifecycleChange(AppLifecycleState.resumed);
        expect(fakeAuth.signOutCalls, 0);
        expect(fakeAuth.isAuthenticated, isTrue);

        // Background at 10:25, detached at 10:50 (must NOT reset timer), resume at 10:56 (+31m) -> signs out
        await ctrl.handleAppLifecycleChange(AppLifecycleState.paused);
        now = now.add(const Duration(minutes: 25));
        await ctrl.handleAppLifecycleChange(AppLifecycleState.detached);
        now = now.add(const Duration(minutes: 6));
        await ctrl.handleAppLifecycleChange(AppLifecycleState.resumed);

        expect(fakeAuth.signOutCalls, 1);
        expect(fakeAuth.isAuthenticated, isFalse);
        expect(
          container.read(loginTimeoutProvider).expiredNoticeMessage,
          contains('30 menit'),
        );
      },
    );

    test(
      'supports disabling timeout and custom durations across cold app restarts',
      () async {
        SharedPreferences.setMockInitialValues({});
        final fakeAuth = _TimeoutTestAuthRepository(authenticated: true);
        var now = DateTime.utc(2026, 12, 26, 12, 0, 0);

        final container1 = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            appClockProvider.overrideWithValue(() => now),
          ],
        );
        final ctrl1 = container1.read(loginTimeoutProvider.notifier);
        await ctrl1.setTimeoutMinutes(15);
        await ctrl1.handleAppLifecycleChange(AppLifecycleState.paused);
        container1.dispose();

        // Re-open app 20 minutes later (cold start > 15m custom limit) -> logs out
        now = now.add(const Duration(minutes: 20));
        final container2 = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeAuth),
            appClockProvider.overrideWithValue(() => now),
          ],
        );
        await container2
            .read(loginTimeoutProvider.notifier)
            .initializeAndCheckStartup();
        expect(fakeAuth.signOutCalls, 1);
        expect(
          container2.read(loginTimeoutProvider).expiredNoticeMessage,
          contains('15 menit'),
        );

        // Re-sign in, disable timeout, close for 3 hours -> stays signed in
        fakeAuth.authenticated = true;
        await container2.read(loginTimeoutProvider.notifier).onSignedIn();
        await container2.read(loginTimeoutProvider.notifier).setEnabled(false);
        await container2
            .read(loginTimeoutProvider.notifier)
            .handleAppLifecycleChange(AppLifecycleState.paused);
        now = now.add(const Duration(hours: 3));
        await container2
            .read(loginTimeoutProvider.notifier)
            .handleAppLifecycleChange(AppLifecycleState.resumed);
        expect(fakeAuth.signOutCalls, 1);
        expect(fakeAuth.isAuthenticated, isTrue);

        container2.dispose();
        fakeAuth.dispose();
      },
    );
  });

  testWidgets(
    'LoginTimeoutSettingsCard allows toggling ON/OFF, presets, and custom minutes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final fakeAuth = _TimeoutTestAuthRepository(authenticated: true);
      addTearDown(fakeAuth.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(fakeAuth)],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: LoginTimeoutSettingsCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Batas Waktu Sesi Otomatis'), findsOneWidget);
      expect(find.text('30 menit'), findsWidgets);

      // Select 15 menit preset
      await tester.tap(find.text('15 menit'));
      await tester.pumpAndSettle();
      expect(find.textContaining('lebih dari 15 menit'), findsOneWidget);

      // Set custom 45 menit
      await tester.tap(find.text('Atur Waktu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '45');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('45 menit'), findsOneWidget);
      expect(find.text('Atur (45 menit)'), findsOneWidget);

      // Toggle OFF hides duration presets
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Durasi Timeout'), findsNothing);
      expect(
        find.text('Nonaktif — akun tetap masuk saat aplikasi ditutup'),
        findsOneWidget,
      );
    },
  );
}
