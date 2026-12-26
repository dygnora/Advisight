import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../widgets/admin_pa_assignment_tab.dart';
import '../widgets/admin_pa_management_tab.dart';
import '../widgets/admin_student_account_tab.dart';

/// Admin-only hub consolidating PA Registration Approval, 1:1 Student Account
/// Provisioning, and Flexible Per-Student PA Assignment.
class AdminManagementHubScreen extends ConsumerWidget {
  const AdminManagementHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentAdvisorProvider);

    return profileAsync.when(
      loading: () =>
          const LoadingStateView(message: 'Memeriksa hak akses Admin...'),
      error: (err, _) => ErrorStateView(
        title: 'Gagal Memeriksa Hak Akses',
        message: err.toString(),
        onRetry: () => ref.invalidate(currentAdvisorProvider),
      ),
      data: (profile) {
        if (profile == null || !profile.isAdmin) {
          return const ErrorStateView(
            icon: Icons.lock_outline_rounded,
            title: 'Akses Manajemen Dibatasi',
            message:
                'Menu manajemen akun dan penugasan PA hanya tersedia untuk Admin sistem.',
          );
        }

        return DefaultTabController(
          length: 3,
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final useScrollable = constraints.maxWidth < 340;
                  return TabBar(
                    isScrollable: useScrollable,
                    tabAlignment: useScrollable
                        ? TabAlignment.center
                        : TabAlignment.fill,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.verified_user_outlined),
                        child: Text(
                          'Akun PA',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Tab(
                        icon: Icon(Icons.person_add_alt_1_outlined),
                        child: Text(
                          'Akun Mahasiswa',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Tab(
                        icon: Icon(Icons.assignment_ind_outlined),
                        child: Text(
                          'Penugasan PA',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const Expanded(
                child: TabBarView(
                  children: [
                    AdminPaManagementTab(),
                    AdminStudentAccountTab(),
                    AdminPaAssignmentTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
