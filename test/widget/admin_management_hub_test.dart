import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/failure.dart';
import 'package:advisight/core/theme/app_theme.dart';
import 'package:advisight/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:advisight/features/admin/data/repositories/admin_management_repository_impl.dart';
import 'package:advisight/features/admin/domain/entities/admin_management_models.dart';
import 'package:advisight/features/admin/presentation/pages/admin_management_hub_screen.dart';
import 'package:advisight/features/admin/presentation/providers/admin_providers.dart';
import 'package:advisight/features/auth/domain/entities/advisor_profile.dart';
import 'package:advisight/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminRemoteDataSource implements AdminRemoteDataSource {
  int callCount = 0;
  String? lastApprovedId;
  String? lastRejectedId;
  String? lastRejectReason;
  StudentProvisioningRequest? lastProvisionRequest;
  List<String>? lastAssignedIds;
  bool lastTransferFlag = false;
  String? lastUnassignedRespondentId;

  List<AdminAdvisorAccount> advisors = [
    AdminAdvisorAccount(
      userId: 'pa-pending-1',
      fullName: 'Calon PA Baru',
      email: 'calon.pa@kampus.ac.id',
      isEmailVerified: true,
      approvalStatus: AdvisorApprovalStatus.pending,
      identityNote: 'NIDN 04010188',
      createdAt: DateTime.utc(2026, 12, 1),
    ),
    AdminAdvisorAccount(
      userId: 'pa-approved-1',
      fullName: 'Dosen Aktif Satu',
      email: 'pa1@kampus.ac.id',
      isEmailVerified: true,
      approvalStatus: AdvisorApprovalStatus.approved,
      createdAt: DateTime.utc(2026, 11, 1),
      activeStudentCount: 1,
    ),
  ];

  final List<UnlinkedRespondentCandidate> unlinked = [
    const UnlinkedRespondentCandidate(
      respondentId: 'resp-10',
      respondentCode: 'RSP-010',
      fullName: 'Mahasiswa Siap Akun',
      nim: '1124160999',
      classType: ClassType.malam,
      cohortYear: 2024,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'conc-1',
      concentrationName: 'Software Engineering',
    ),
  ];

  final List<LinkedStudentAccount> linked = [];

  final List<AdminAssignmentCandidate> candidates = [
    const AdminAssignmentCandidate(
      respondentId: 'resp-10',
      respondentCode: 'RSP-010',
      fullName: 'Mahasiswa Belum PA',
      nim: '1124160999',
      classType: ClassType.malam,
      cohortYear: 2024,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'conc-1',
      concentrationName: 'Software Engineering',
    ),
    const AdminAssignmentCandidate(
      respondentId: 'resp-11',
      respondentCode: 'RSP-011',
      fullName: 'Mahasiswa Sudah PA',
      nim: '1124160888',
      classType: ClassType.shift,
      cohortYear: 2024,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'conc-1',
      concentrationName: 'Software Engineering',
      activeAdvisorId: 'pa-other',
      activeAdvisorName: 'Dosen PA Lain',
    ),
  ];

  @override
  Future<List<AdminAdvisorAccount>> fetchAdvisors() async {
    callCount++;
    return advisors;
  }

  @override
  Future<void> approveAdvisor(String advisorUserId) async {
    callCount++;
    lastApprovedId = advisorUserId;
  }

  @override
  Future<void> rejectAdvisor(
    String advisorUserId, {
    required String reason,
  }) async {
    callCount++;
    lastRejectedId = advisorUserId;
    lastRejectReason = reason;
  }

  @override
  Future<void> setAdvisorStatus(
    String advisorUserId, {
    required AdvisorApprovalStatus status,
    String? reason,
  }) async {
    callCount++;
  }

  @override
  Future<List<UnlinkedRespondentCandidate>> fetchUnlinkedRespondents() async {
    callCount++;
    return unlinked;
  }

  @override
  Future<List<LinkedStudentAccount>> fetchLinkedStudentAccounts() async {
    callCount++;
    return linked;
  }

  @override
  Future<StudentProvisioningResult> provisionStudentAccount(
    StudentProvisioningRequest request,
  ) async {
    callCount++;
    lastProvisionRequest = request;
    return StudentProvisioningResult(
      userId: 'stu-new-1',
      respondentId: request.respondentId,
      email: request.email,
      message: 'Undangan aktivasi akun telah dikirim ke ${request.email}.',
    );
  }

  @override
  Future<List<AdminAssignmentCandidate>> fetchAssignmentCandidates() async {
    callCount++;
    return candidates;
  }

  @override
  Future<List<AdvisorAssignmentHistoryItem>> fetchAssignmentHistory({
    String? advisorId,
    String? respondentId,
  }) async {
    callCount++;
    return [
      AdvisorAssignmentHistoryItem(
        assignmentId: 'hist-1',
        advisorId: 'pa-approved-1',
        advisorName: 'Dosen Aktif Satu',
        respondentId: 'resp-11',
        studentName: 'Mahasiswa Sudah PA',
        studentNim: '1124160888',
        classType: ClassType.shift,
        concentrationName: 'Software Engineering',
        isActive: false,
        assignedAt: DateTime.utc(2026, 10, 1),
        endedAt: DateTime.utc(2026, 12, 1),
      ),
    ];
  }

  @override
  Future<void> assignStudentsToAdvisor({
    required String advisorId,
    required List<String> respondentIds,
    bool transferExisting = false,
    String? note,
  }) async {
    callCount++;
    lastAssignedIds = respondentIds;
    lastTransferFlag = transferExisting;
  }

  @override
  Future<void> transferStudentAdvisor({
    required String respondentId,
    required String newAdvisorId,
    String? note,
  }) async {
    callCount++;
  }

  @override
  Future<void> unassignStudentAdvisor({
    required String respondentId,
    String? note,
  }) async {
    callCount++;
    lastUnassignedRespondentId = respondentId;
  }
}

void main() {
  final adminUser = AdvisorProfile(
    id: 'adm-1',
    fullName: 'Admin Utama',
    role: AppUserRole.admin,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    email: 'admin@kampus.ac.id',
  );

  final advisorUser = AdvisorProfile(
    id: 'pa-1',
    fullName: 'Dosen PA',
    role: AppUserRole.advisor,
    isEmailVerified: true,
    approvalStatus: AdvisorApprovalStatus.approved,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  final studentUser = AdvisorProfile(
    id: 'stu-1',
    fullName: 'Mahasiswa',
    role: AppUserRole.student,
    linkedRespondentId: 'resp-1',
    isStudentAccountActive: true,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  group('AdminManagementRepository Role Guards & Validations', () {
    test('rejects PA and Student actors before calling datasource', () async {
      final remote = _FakeAdminRemoteDataSource();
      final repo = AdminManagementRepositoryImpl(remote);

      for (final actor in [advisorUser, studentUser]) {
        await expectLater(
          () => repo.fetchAdvisors(actor: actor),
          throwsA(
            isA<AuthorizationFailure>().having(
              (f) => f.code,
              'code',
              'ADMIN_ROLE_REQUIRED',
            ),
          ),
        );
        await expectLater(
          () => repo.provisionStudentAccount(
            actor: actor,
            request: const StudentProvisioningRequest(
              respondentId: 'resp-1',
              email: 'mhs@kampus.ac.id',
            ),
          ),
          throwsA(isA<AuthorizationFailure>()),
        );
      }
      expect(remote.callCount, 0);
    });

    test('validates inputs and forwards valid Admin calls cleanly', () async {
      final remote = _FakeAdminRemoteDataSource();
      final repo = AdminManagementRepositoryImpl(remote);

      await expectLater(
        () => repo.rejectAdvisor(
          actor: adminUser,
          advisorUserId: 'pa-1',
          reason: '   ',
        ),
        throwsA(isA<ValidationFailure>()),
      );

      final result = await repo.provisionStudentAccount(
        actor: adminUser,
        request: const StudentProvisioningRequest(
          respondentId: 'resp-10',
          email: '1124160999@global.ac.id',
        ),
      );
      expect(result.userId, 'stu-new-1');
      expect(remote.lastProvisionRequest?.respondentId, 'resp-10');
    });
  });

  group('AdminManagementHubScreen Widget Flow', () {
    testWidgets('blocks non-admin access cleanly', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentAdvisorProvider.overrideWith((_) async => advisorUser),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: AdminManagementHubScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Akses Manajemen Dibatasi'), findsOneWidget);
    });

    testWidgets(
      'Admin can review PA, trigger passwordless Student invite, and assign selected students',
      (tester) async {
        final remote = _FakeAdminRemoteDataSource();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentAdvisorProvider.overrideWith((_) async => adminUser),
              adminRemoteDataSourceProvider.overrideWithValue(remote),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const Scaffold(body: AdminManagementHubScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tab 1: PA approval
        expect(find.text('Calon PA Baru'), findsOneWidget);
        await tester.tap(find.text('Setujui'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Setujui'),
          ),
        );
        await tester.pumpAndSettle();
        expect(remote.lastApprovedId, 'pa-pending-1');

        // Tab 2: Student provisioning (no password field)
        await tester.tap(find.text('Akun Mahasiswa'));
        await tester.pumpAndSettle();
        expect(find.text('Mahasiswa Siap Akun'), findsOneWidget);
        await tester.tap(find.text('Buat Akun'));
        await tester.pumpAndSettle();
        expect(find.text('Email Mahasiswa'), findsOneWidget);
        expect(find.textContaining('Kata Sandi Mahasiswa'), findsNothing);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Mahasiswa'),
          '1124160999@global.ac.id',
        );
        await tester.tap(find.text('Kirim Undangan Akun'));
        await tester.pumpAndSettle();
        expect(remote.lastProvisionRequest?.respondentId, 'resp-10');
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();

        // Tab 3: Explicit student assignment & history toggle
        await tester.tap(find.text('Penugasan PA'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Mahasiswa Belum PA'), findsOneWidget);
        await tester.tap(find.textContaining('Mahasiswa Belum PA'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Tugaskan 1 Mahasiswa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Konfirmasi Penugasan'));
        await tester.pumpAndSettle();
        expect(remote.lastAssignedIds, ['resp-10']);

        // Switch to assignment history
        await tester.tap(find.text('Riwayat Penugasan'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Histori'), findsOneWidget);
      },
    );
  });
}
