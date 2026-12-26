import 'dart:async';

import 'package:advisight/app.dart';
import 'package:advisight/core/config/app_environment_config.dart';
import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/domain/entities/pa_registration_result.dart';
import 'package:advisight/features/auth/domain/repositories/auth_repository.dart';
import 'package:advisight/features/auth/presentation/pages/advisor_registration_status_screen.dart';
import 'package:advisight/features/auth/presentation/pages/pa_registration_screen.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:advisight/features/dashboard/presentation/pages/main_shell_screen.dart';
import 'package:advisight/features/students/data/datasources/student_academic_remote_datasource.dart';
import 'package:advisight/features/students/domain/entities/instrument_reference.dart';
import 'package:advisight/features/students/presentation/providers/student_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _OnboardingFakeAuthRepository implements AuthRepository {
  _OnboardingFakeAuthRepository({this.activeProfile});

  AdvisorProfile? activeProfile;
  final _controller = StreamController<bool>.broadcast();
  bool signOutCalled = false;
  int registerCalls = 0;
  int resendCalls = 0;
  int resubmitCalls = 0;
  String? lastRegisteredName;
  String? lastRegisteredEmail;
  String? lastResubmittedName;
  String? lastResubmittedNote;

  @override
  bool get isAuthenticated => activeProfile != null;

  @override
  String? get currentUserId => activeProfile?.id;

  @override
  Stream<bool> watchAuthenticatedState() => _controller.stream;

  @override
  Future<AdvisorProfile?> getCurrentAdvisorProfile() async => activeProfile;

  @override
  Future<AdvisorProfile> signIn({
    required String email,
    required String password,
  }) async => activeProfile!;

  @override
  Future<AdvisorProfile> signInStudentWithNim({
    required String nim,
    required String password,
  }) async => activeProfile!;

  @override
  Future<DateTime> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async => DateTime.utc(2026, 12, 25);

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    activeProfile = null;
    _controller.add(false);
  }

  @override
  Future<PaRegistrationResult> registerAdvisor({
    required String fullName,
    required String email,
    required String password,
    String? identityNote,
  }) async {
    registerCalls++;
    lastRegisteredName = fullName;
    lastRegisteredEmail = email;
    return PaRegistrationResult(
      email: email.trim(),
      requiresEmailVerification: false,
      message:
          'Pendaftaran berhasil dikirim. Akun Dosen PA Anda menunggu verifikasi dan persetujuan Admin.',
    );
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    resendCalls++;
  }

  @override
  Future<void> resubmitAdvisorRegistration({
    required String fullName,
    String? identityNote,
  }) async {
    resubmitCalls++;
    lastResubmittedName = fullName;
    lastResubmittedNote = identityNote;
    if (activeProfile != null) {
      activeProfile = activeProfile!.copyWith(
        fullName: fullName.trim(),
        identityNote: identityNote?.trim(),
        approvalStatus: AdvisorApprovalStatus.pending,
        rejectionReason: '',
      );
    }
  }

  @override
  Future<AdvisorProfile> updateProfileFullName({
    required String fullName,
  }) => throw UnimplementedError();

  void dispose() => _controller.close();
}

class _UnusedStudentRemoteDataSource implements StudentAcademicRemoteDataSource {
  int callCount = 0;

  @override
  Future<AcademicRawBundle> fetchAcademicRawBundle() async {
    callCount++;
    throw StateError('Pending/Rejected/Suspended PA must never fetch students');
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async => null;
}

void main() {
  testWidgets('PaRegistrationScreen validates NIDN, prevents role selection, and shows admin approval wait state', (
    tester,
  ) async {
    final fakeAuth = _OnboardingFakeAuthRepository();
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fakeAuth)],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PaRegistrationScreen(),
        ),
      ),
    );

    // No role picker on PA registration and clean NIDN label
    expect(find.byType(DropdownButtonFormField<AppUserRole>), findsNothing);
    expect(find.text('NIDN'), findsOneWidget);
    expect(find.textContaining('Opsional'), findsNothing);
    expect(find.textContaining('Prodi'), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dr. Dewi Lestari');
    await tester.enterText(fields.at(1), 'dewi@kampus.ac.id');
    await tester.enterText(fields.at(2), '0412088501');
    await tester.enterText(fields.at(3), 'DosenPass123');
    await tester.enterText(fields.at(4), 'DosenPass123');

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();

    await tester.ensureVisible(find.text('Ajukan Registrasi Dosen PA'));
    await tester.tap(find.text('Ajukan Registrasi Dosen PA'));
    await tester.pumpAndSettle();

    expect(fakeAuth.registerCalls, 1);
    expect(fakeAuth.lastRegisteredEmail, 'dewi@kampus.ac.id');
    expect(find.text('Menunggu Persetujuan Admin'), findsOneWidget);
    expect(find.text('Verifikasi Email Diperlukan'), findsNothing);
    expect(find.text('Kirim Ulang Email Verifikasi'), findsNothing);
  });

  testWidgets('AuthGate blocks pending PA from MainShellScreen and student data', (
    tester,
  ) async {
    final pendingProfile = AdvisorProfile(
      id: 'pa-pend',
      fullName: 'Calon PA Pending',
      role: AppUserRole.advisor,
      isEmailVerified: true,
      approvalStatus: AdvisorApprovalStatus.pending,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      email: 'pending@kampus.ac.id',
    );
    final fakeAuth = _OnboardingFakeAuthRepository(
      activeProfile: pendingProfile,
    );
    addTearDown(fakeAuth.dispose);
    final remoteDs = _UnusedStudentRemoteDataSource();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          studentAcademicRemoteDataSourceProvider.overrideWithValue(remoteDs),
          appEnvironmentConfigProvider.overrideWithValue(
            const AppEnvironmentConfig(environment: AppEnvironment.development),
          ),
        ],
        child: const AdvisightApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AdvisorRegistrationStatusScreen), findsOneWidget);
    expect(find.byType(MainShellScreen), findsNothing);
    expect(find.text('Menunggu Persetujuan Admin'), findsOneWidget);
    expect(remoteDs.callCount, 0);
  });

  testWidgets('Rejected PA sees reason and can resubmit back to pending', (
    tester,
  ) async {
    final rejectedProfile = AdvisorProfile(
      id: 'pa-rej',
      fullName: 'Calon PA Ditolak',
      role: AppUserRole.advisor,
      isEmailVerified: true,
      approvalStatus: AdvisorApprovalStatus.rejected,
      identityNote: '0412088501',
      rejectionReason: 'Mohon cantumkan NIDN resmi.',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      email: 'rejected@kampus.ac.id',
    );
    final fakeAuth = _OnboardingFakeAuthRepository(
      activeProfile: rejectedProfile,
    );
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fakeAuth)],
        child: const AdvisightApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Registrasi Ditolak'), findsOneWidget);
    expect(
      find.textContaining('Mohon cantumkan NIDN resmi.'),
      findsOneWidget,
    );
    expect(find.text('Ajukan Ulang Registrasi'), findsOneWidget);

    await tester.ensureVisible(find.text('Ajukan Ulang Registrasi'));
    await tester.tap(find.text('Ajukan Ulang Registrasi'));
    await tester.pumpAndSettle();

    expect(fakeAuth.resubmitCalls, 1);
    expect(find.text('Menunggu Persetujuan Admin'), findsOneWidget);
  });

  testWidgets('Suspended PA is blocked and cannot self-resubmit', (tester) async {
    final suspendedProfile = AdvisorProfile(
      id: 'pa-susp',
      fullName: 'PA Nonaktif',
      role: AppUserRole.advisor,
      isEmailVerified: true,
      approvalStatus: AdvisorApprovalStatus.suspended,
      rejectionReason: 'Akun dinonaktifkan sementara.',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      email: 'suspended@kampus.ac.id',
    );
    final fakeAuth = _OnboardingFakeAuthRepository(
      activeProfile: suspendedProfile,
    );
    addTearDown(fakeAuth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(fakeAuth)],
        child: const AdvisightApp(skipSplash: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Akun Dinonaktifkan'), findsOneWidget);
    expect(find.byType(MainShellScreen), findsNothing);
    expect(find.text('Ajukan Ulang Registrasi'), findsNothing);
  });
}
