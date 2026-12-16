import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/advisight_brand_mark.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../profile/presentation/pages/profile_settings_screen.dart';
import '../../../students/presentation/pages/student_list_screen.dart';
import '../providers/dashboard_providers.dart';
import 'dashboard_screen.dart';

enum _ShellProfileMenuAction { openProfile, signOut }

/// Authenticated adaptive 3-destination shell for Academic Advisors (Dosen PA).
///
/// Uses a bottom [NavigationBar] on mobile (`< 760px`) and an adaptive
/// [NavigationRail] on tablet/desktop (`>= 760px`).
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({super.key});

  static const _subtitles = [
    'Ringkasan Pendampingan',
    'Direktori Mahasiswa',
    'Profil & Pengaturan',
  ];

  static const _pages = <Widget>[
    DashboardScreen(),
    StudentListScreen(),
    ProfileSettingsScreen(),
  ];

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Sesi Dosen Pembimbing Akademik akan diakhiri pada perangkat ini.',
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
    final selectedIndex = ref.watch(shellTabIndexProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final advisorAsync = ref.watch(currentAdvisorProvider);
    final advisorName = advisorAsync.maybeWhen(
      data: (advisor) => advisor?.fullName,
      orElse: () => null,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTabletOrDesktop = constraints.maxWidth >= 760;
        final isExtendedRail = constraints.maxWidth >= 1024;

        final bodyContent = IndexedStack(
          index: selectedIndex,
          children: _pages,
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
                  _subtitles[selectedIndex],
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
                tooltip: 'Menu Profil Dosen PA',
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
                          AppConstants.advisorShortRoleDisplay,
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
                      title: Text('Profil Dosen PA'),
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
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: Text('Dashboard'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.people_outline_rounded),
                          selectedIcon: Icon(Icons.people_rounded),
                          label: Text('Mahasiswa'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: Text('Profil'),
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
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: 'Dashboard',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.people_outline_rounded),
                      selectedIcon: Icon(Icons.people_rounded),
                      label: 'Mahasiswa',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: 'Profil',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
