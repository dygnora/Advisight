import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/advisight_brand_mark.dart';
import '../../../admin/presentation/pages/admin_management_hub_screen.dart';
import '../../../auth/presentation/pages/advisor_registration_status_screen.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../profile/presentation/pages/profile_settings_screen.dart';
import '../../../student_portal/presentation/pages/student_portal_screen.dart';
import '../../../students/presentation/pages/student_list_screen.dart';
import '../providers/dashboard_providers.dart';
import 'dashboard_screen.dart';

enum _ShellProfileMenuAction { openProfile, signOut }

/// Authenticated adaptive shell for Admin (4 destinations including Manajemen)
/// and approved Dosen PA (3 destinations). Delegates Students directly to
/// [StudentPortalShellScreen] and unapproved PAs to
/// [AdvisorRegistrationStatusScreen].
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Sesi akun Anda akan diakhiri pada perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(signOutAdvisorUseCaseProvider).call();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final advisor = advisorAsync.asData?.value;

    if (advisor != null && advisor.isStudent) {
      return StudentPortalShellScreen(profile: advisor);
    }
    if (advisor != null && advisor.isAdvisor && !advisor.isApprovedAdvisor) {
      return AdvisorRegistrationStatusScreen(profile: advisor);
    }

    final isAdmin = advisor?.isAdmin ?? false;
    final rawSelectedIndex = ref.watch(shellTabIndexProvider);
    final maxIndex = isAdmin ? ShellTabs.adminManagement : ShellTabs.profile;
    final selectedIndex =
        rawSelectedIndex > maxIndex ? ShellTabs.dashboard : rawSelectedIndex;

    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final advisorName = advisor?.fullName;
    final roleLabel = advisor?.displayRoleLabel ?? AppConstants.advisorRoleDisplay;

    final subtitles = <String>[
      'Ringkasan Pendampingan',
      'Direktori Mahasiswa',
      'Profil & Pengaturan',
      if (isAdmin) 'Manajemen Akun & Penugasan',
    ];

    final pages = <Widget>[
      const DashboardScreen(),
      const StudentListScreen(),
      const ProfileSettingsScreen(),
      if (isAdmin) const AdminManagementHubScreen(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTabletOrDesktop = constraints.maxWidth >= 760;
        final isExtendedRail = constraints.maxWidth >= 1024;

        final bodyContent = IndexedStack(
          index: selectedIndex,
          children: pages,
        );

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const AdvisightBrandMark(
              compact: true,
              iconSize: 18,
              showTagline: false,
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  subtitles[selectedIndex],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
              ),
              PopupMenuButton<_ShellProfileMenuAction>(
                tooltip: 'Menu Profil Akun',
                icon: const Icon(Icons.account_circle_outlined),
                onSelected: (action) {
                  switch (action) {
                    case _ShellProfileMenuAction.openProfile:
                      ref
                          .read(shellTabIndexProvider.notifier)
                          .setTab(ShellTabs.profile);
                    case _ShellProfileMenuAction.signOut:
                      _confirmSignOut(context, ref);
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem<_ShellProfileMenuAction>(
                    enabled: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          advisorName ?? AppConstants.advisorShortRoleDisplay,
                          style: Theme.of(ctx).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          roleLabel,
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<_ShellProfileMenuAction>(
                    value: _ShellProfileMenuAction.openProfile,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.person_outline_rounded),
                      title: Text('Profil Akun'),
                    ),
                  ),
                  PopupMenuItem<_ShellProfileMenuAction>(
                    value: _ShellProfileMenuAction.signOut,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.logout_rounded,
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                      title: Text(
                        'Keluar dari Akun',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: isTabletOrDesktop
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: selectedIndex,
                      extended: isExtendedRail,
                      labelType: isExtendedRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      onDestinationSelected: (index) => ref
                          .read(shellTabIndexProvider.notifier)
                          .setTab(index),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: Text('Dashboard'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.people_outline_rounded),
                          selectedIcon: Icon(Icons.people_rounded),
                          label: Text('Mahasiswa'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: Text('Profil'),
                        ),
                        if (isAdmin)
                          const NavigationRailDestination(
                            icon: Icon(Icons.admin_panel_settings_outlined),
                            selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                            label: Text('Manajemen'),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: bodyContent),
                  ],
                )
              : bodyContent,
          bottomNavigationBar: isTabletOrDesktop
              ? null
              : NavigationBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (index) =>
                      ref.read(shellTabIndexProvider.notifier).setTab(index),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: 'Dashboard',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.people_outline_rounded),
                      selectedIcon: Icon(Icons.people_rounded),
                      label: 'Mahasiswa',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: 'Profil',
                    ),
                    if (isAdmin)
                      const NavigationDestination(
                        icon: Icon(Icons.admin_panel_settings_outlined),
                        selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                        label: 'Manajemen',
                      ),
                  ],
                ),
        );
      },
    );
  }
}
