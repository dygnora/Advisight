import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/academic_analysis/presentation/pages/technical_diagnostics_screen.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/profile/presentation/pages/profile_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this._advisor);

  final AdvisorProfile? _advisor;

  @override
  bool get isAuthenticated => _advisor != null;

  @override
  String? get currentUserId => _advisor?.id;

  @override
  Stream<bool> watchAuthenticatedState() => Stream.value(_advisor != null);

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => _advisor;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => _advisor!;

  @override
  Future<void> signOut() async {}
}

void main() {
  final adminUser = AdvisorProfile(
    id: 'adm-1',
    fullName: 'Dr. Hendra Wijaya',
    backendRole: AdvisorBackendRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'hendra@kampus.ac.id',
  );

  final interviewerUser = AdvisorProfile(
    id: 'int-1',
    fullName: 'Petugas Input',
    backendRole: AdvisorBackendRole.interviewer,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'petugas@kampus.ac.id',
  );

  group('TechnicalDiagnosticsScreen & Profile Dev Link', () {
    testWidgets(
      'blocks direct access in production mode and for non-admin users',
      (tester) async {
        // 1. Production mode with Admin
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.production,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TechnicalDiagnosticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Diagnostik Dibatasi'), findsOneWidget);
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsNothing);

        // 2. Development mode with non-admin (interviewer)
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(interviewerUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TechnicalDiagnosticsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Diagnostik Dibatasi'), findsOneWidget);
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsNothing);
      },
    );

    testWidgets(
      'renders non-secret Fuzzy (27 rules) and Forward Chaining (R01-R16) diagnostics for Admin in dev mode and opens from ProfileSettingsScreen',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.development,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: ProfileSettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final devButton = find.text('Diagnostik Teknis Internal (Dev)');
        await tester.ensureVisible(devButton);
        expect(devButton, findsOneWidget);

        await tester.tap(devButton);
        await tester.pumpAndSettle();

        expect(find.byType(TechnicalDiagnosticsScreen), findsOneWidget);
        expect(find.text('Diagnostik Teknis (Internal)'), findsOneWidget);
        expect(find.textContaining('Daftar 27 Aturan Fuzzy'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Aturan aktif: 16 aturan (R01–R16)'),
          300,
          scrollable: find.descendant(
            of: find.byType(TechnicalDiagnosticsScreen),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          find.textContaining('Aturan aktif: 16 aturan (R01–R16)'),
          findsOneWidget,
        );
        expect(find.textContaining('SUPABASE_ANON_KEY'), findsNothing);
      },
    );

    testWidgets(
      'hides Diagnostik Teknis Internal link completely in ProfileSettingsScreen during production mode',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appEnvironmentConfigProvider.overrideWithValue(
                const AppEnvironmentConfig(
                  environment: AppEnvironment.production,
                ),
              ),
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(adminUser),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: ProfileSettingsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Diagnostik Teknis Internal (Dev)'), findsNothing);
      },
    );
  });
}
