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
  String? lastDeletedAdvisorId;
  String? lastDeleteAdminPassword;
  String? lastPasswordResetUserId;
  String? lastResetPassword;
  StudentProvisioningRequest? lastProvisionRequest;
  List<String>? lastBulkActivationIds;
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
    const UnlinkedRespondentCandidate(
      respondentId: 'resp-12',
      respondentCode: 'RSP-012',
      fullName: 'Mahasiswa Kedua NIM Nol',
      nim: '0124160002',
      classType: ClassType.shift,
      cohortYear: 2024,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'conc-1',
      concentrationName: 'Software Engineering',
    ),
  ];

  final List<LinkedStudentAccount> linked = [
    LinkedStudentAccount(
      userId: 'stu-existing-1',
      loginNim: '1124160888',
      isActive: true,
      linkedAt: DateTime.utc(2026, 12, 10),
      respondentId: 'resp-11',
      fullName: 'Mahasiswa Sudah PA',
      nim: '1124160888',
      classType: ClassType.shift,
      cohortYear: 2024,
      studyProgramName: 'Teknik Informatika',
      concentrationName: 'Software Engineering',
      initialPasswordChangeRecommended: true,
    ),
  ];

  List<AdminAssignmentCandidate> candidates = [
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
  Future<void> deleteAdvisor({
    required String advisorUserId,
    required String adminPassword,
  }) async {
    callCount++;
    lastDeletedAdvisorId = advisorUserId;
    lastDeleteAdminPassword = adminPassword;
    advisors = advisors
        .where((a) => a.userId != advisorUserId)
        .toList(growable: false);
    candidates = candidates
        .map(
          (c) => c.activeAdvisorId == advisorUserId
              ? AdminAssignmentCandidate(
                  respondentId: c.respondentId,
                  respondentCode: c.respondentCode,
                  fullName: c.fullName,
                  nim: c.nim,
                  classType: c.classType,
                  cohortYear: c.cohortYear,
                  studyProgramId: c.studyProgramId,
                  studyProgramName: c.studyProgramName,
                  concentrationId: c.concentrationId,
                  concentrationName: c.concentrationName,
                )
              : c,
        )
        .toList(growable: false);
  }

  @override
  Future<void> resetManagedUserPassword({
    required String targetUserId,
    required String newPassword,
  }) async {
    callCount++;
    lastPasswordResetUserId = targetUserId;
    lastResetPassword = newPassword;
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
      loginNim: '1124160999',
      message: 'Akun diaktifkan menggunakan NIM.',
      items: [
        BulkStudentActivationItem(
          respondentId: request.respondentId,
          nim: '1124160999',
          fullName: 'Mahasiswa Siap Akun',
          status: 'ACTIVATED',
          userId: 'stu-new-1',
          message: 'Akun diaktifkan.',
        ),
      ],
    );
  }

  @override
  Future<StudentProvisioningResult> activateStudentAccountsBulk(
    List<String> respondentIds,
  ) async {
    callCount++;
    lastBulkActivationIds = respondentIds;
    return StudentProvisioningResult(
      userId: 'stu-new-1',
      respondentId: respondentIds.first,
      loginNim: '1124160999',
      message: 'Aktivasi massal selesai: ${respondentIds.length} diaktifkan.',
      totalRequested: respondentIds.length,
      activatedCount: respondentIds.length,
      items: respondentIds
          .map(
            (id) => BulkStudentActivationItem(
              respondentId: id,
              status: 'ACTIVATED',
              message: 'Akun diaktifkan.',
            ),
          )
          .toList(growable: false),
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
        ),
      );
      expect(result.userId, 'stu-new-1');
      expect(remote.lastProvisionRequest?.respondentId, 'resp-10');

      final bulkRes = await repo.activateStudentAccountsBulk(
        actor: adminUser,
        respondentIds: ['resp-10', 'resp-12', 'resp-10'],
      );
      expect(bulkRes.activatedCount, 2);
      expect(remote.lastBulkActivationIds, ['resp-10', 'resp-12']);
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

        // Tab 2: Student NIM bulk & single activation (no email/password dialog)
        await tester.tap(find.text('Akun Mahasiswa'));
        await tester.pumpAndSettle();
        expect(find.text('Mahasiswa Siap Akun'), findsOneWidget);
        expect(find.text('Mahasiswa Kedua NIM Nol'), findsOneWidget);

        // Select all & bulk activate without email prompt
        await tester.tap(find.textContaining('Pilih Semua'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aktivasi Terpilih (2)'));
        await tester.pumpAndSettle();
        expect(find.text('Email Mahasiswa'), findsNothing);
        await tester.tap(find.text('Aktivasi (2)'));
        await tester.pumpAndSettle();
        expect(remote.lastBulkActivationIds, ['resp-10', 'resp-12']);
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();

        // Check Sudah Aktif shows password status badge
        await tester.tap(find.text('Sudah Aktif'));
        await tester.pumpAndSettle();
        expect(find.text('Password Awal Belum Diubah'), findsOneWidget);

        // Tab 3: Explicit student assignment & history toggle
        await tester.tap(find.text('Penugasan PA'));
        await tester.pumpAndSettle();
        expect(find.text('Dosen PA Aktif'), findsOneWidget);
        expect(find.textContaining('Tugaskan '), findsNothing);
        expect(find.textContaining('Mahasiswa Belum PA'), findsOneWidget);
        await tester.tap(find.textContaining('Mahasiswa Belum PA'));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Tugaskan 1 Mahasiswa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Konfirmasi Penugasan'));
        await tester.pumpAndSettle();
        expect(remote.lastAssignedIds, ['resp-10']);
        expect(find.textContaining('Tugaskan 1 Mahasiswa'), findsNothing);

        // Switch to assignment history
        await tester.tap(find.text('Riwayat Penugasan'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Histori'), findsOneWidget);
      },
    );

    testWidgets(
      'Renders high-contrast PA filter pills and overflow-free Penugasan PA on narrow 360x640 mobile',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final remote = _FakeAdminRemoteDataSource();
        remote.advisors = [
          ...remote.advisors,
          AdminAdvisorAccount(
            userId: 'pa-long-1',
            fullName: 'Prof. Dr. Ir. Hendrawan Kusuma Wijaya, M.Kom., Ph.D.',
            email: 'hendra@kampus.ac.id',
            isEmailVerified: true,
            approvalStatus: AdvisorApprovalStatus.approved,
            createdAt: DateTime.utc(2026, 11, 2),
            activeStudentCount: 15,
          ),
        ];

        for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                currentAdvisorProvider.overrideWith((_) async => adminUser),
                adminRemoteDataSourceProvider.overrideWithValue(remote),
              ],
              child: MaterialApp(
                key: ValueKey(theme.brightness),
                theme: theme,
                home: const Scaffold(body: AdminManagementHubScreen()),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Verify AdvisightFilterPill fill vs text contrast on Akun PA tab
          final selectedPillMaterial = tester.widget<Material>(
            find.ancestor(
              of: find.text('Menunggu'),
              matching: find.byType(Material),
            ).first,
          );
          final selectedPillText = tester.widget<Text>(find.text('Menunggu'));
          expect(selectedPillMaterial.color, theme.colorScheme.primary);
          expect(selectedPillText.style?.color, theme.colorScheme.onPrimary);
          expect(
            selectedPillText.style?.color,
            isNot(selectedPillMaterial.color),
          );

          final unselectedPillMaterial = tester.widget<Material>(
            find.ancestor(
              of: find.text('PA Aktif'),
              matching: find.byType(Material),
            ).first,
          );
          final unselectedPillText = tester.widget<Text>(find.text('PA Aktif'));
          expect(unselectedPillMaterial.color, theme.cardTheme.color);
          expect(unselectedPillText.style?.color, theme.colorScheme.onSurface);
          expect(
            unselectedPillText.style?.color,
            isNot(unselectedPillMaterial.color),
          );

          // Verify TabBar is balanced (TabAlignment.fill, non-scrollable on 360px)
          final tabBar = tester.widget<TabBar>(find.byType(TabBar));
          expect(tabBar.isScrollable, isFalse);
          expect(tabBar.tabAlignment, TabAlignment.fill);

          // Open Penugasan PA tab on narrow 360x640 screen (zero overflow)
          await tester.ensureVisible(find.text('Penugasan PA'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Penugasan PA'));
          await tester.pumpAndSettle();
          expect(find.text('Dosen PA Aktif'), findsOneWidget);
          expect(find.textContaining('Tugaskan '), findsNothing);
          expect(find.text('Pilih / Batal Hasil Filter'), findsOneWidget);

          // Verify filter pill contrast in Penugasan PA tab as well
          final paSelectedMaterial = tester.widget<Material>(
            find.ancestor(
              of: find.text('Belum Ada PA'),
              matching: find.byType(Material),
            ).first,
          );
          final paSelectedText = tester.widget<Text>(find.text('Belum Ada PA'));
          expect(paSelectedMaterial.color, theme.colorScheme.primary);
          expect(paSelectedText.style?.color, theme.colorScheme.onPrimary);
          expect(paSelectedText.style?.color, isNot(paSelectedMaterial.color));

          final paUnselectedMaterial = tester.widget<Material>(
            find.ancestor(
              of: find.text('Sudah Ada PA'),
              matching: find.byType(Material),
            ).first,
          );
          final paUnselectedText = tester.widget<Text>(find.text('Sudah Ada PA'));
          expect(paUnselectedMaterial.color, theme.cardTheme.color);
          expect(paUnselectedText.style?.color, theme.colorScheme.onSurface);
          expect(paUnselectedText.style?.color, isNot(paUnselectedMaterial.color));

          // Expand optional academic filters cleanly on 360x640
          await tester.ensureVisible(find.text('Filter Akademik'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Filter Akademik'));
          await tester.pumpAndSettle();
          expect(find.text('Filter Akademik Tambahan'), findsOneWidget);

          // Trigger empty search state in Penugasan PA and scroll to empty view
          await tester.enterText(
            find.byType(TextField),
            'tidak-ada-kecocokan-xyz',
          );
          await tester.pumpAndSettle();
          await tester.drag(
            find.byType(CustomScrollView).first,
            const Offset(0, -360),
          );
          await tester.pumpAndSettle();
          expect(find.text('Tidak Ada Mahasiswa Cocok'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'Admin can delete PA via red Hapus PA button after confirming Admin password',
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

        expect(find.text('Calon PA Baru'), findsOneWidget);
        expect(find.byTooltip('Opsi Akun PA'), findsOneWidget);

        await tester.tap(find.byTooltip('Opsi Akun PA'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus PA'), findsOneWidget);

        await tester.tap(find.text('Hapus PA'));
        await tester.pumpAndSettle();

        expect(find.text('Hapus Akun Dosen PA Permanen?'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kata Sandi Admin'),
          'AdminPass123',
        );
        await tester.tap(find.text('Hapus Permanen'));
        await tester.pumpAndSettle();

        expect(remote.lastDeletedAdvisorId, 'pa-pending-1');
        expect(remote.lastDeleteAdminPassword, 'AdminPass123');
        expect(find.text('Calon PA Baru'), findsNothing);
      },
    );

    testWidgets(
      'Admin can reset password for both Dosen PA and Mahasiswa accounts',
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

        // 1. Reset password PA via compact menu
        await tester.tap(find.byTooltip('Opsi Akun PA'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ubah Password'));
        await tester.pumpAndSettle();
        expect(find.text('Ubah Password Dosen PA'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kata Sandi Baru'),
          'DosenBaru123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Konfirmasi Kata Sandi Baru'),
          'DosenBaru123',
        );
        await tester.tap(find.text('Simpan Password'));
        await tester.pumpAndSettle();

        expect(remote.lastPasswordResetUserId, 'pa-pending-1');
        expect(remote.lastResetPassword, 'DosenBaru123');

        // 2. Reset password Mahasiswa (Akun Mahasiswa -> Sudah Aktif)
        await tester.tap(find.text('Akun Mahasiswa'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sudah Aktif'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Ubah Password'));
        await tester.pumpAndSettle();
        expect(find.text('Ubah Password Mahasiswa'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Kata Sandi Baru'),
          'MhsBaru123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Konfirmasi Kata Sandi Baru'),
          'MhsBaru123',
        );
        await tester.tap(find.text('Simpan Password'));
        await tester.pumpAndSettle();

        expect(remote.lastPasswordResetUserId, 'stu-existing-1');
        expect(remote.lastResetPassword, 'MhsBaru123');
      },
    );
  });
}
