import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/constants/route_constants.dart';
import 'core/security/login_timeout_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/widgets/error_state_view.dart';
import 'core/widgets/loading_state_view.dart';
import 'features/academic_analysis/presentation/providers/academic_analysis_providers.dart';
import 'features/academic_analysis/presentation/providers/pdf_export_provider.dart';
import 'features/admin/presentation/providers/admin_providers.dart';
import 'features/auth/domain/entities/advisor_profile.dart';
import 'features/auth/presentation/pages/advisor_registration_status_screen.dart';
import 'features/auth/presentation/pages/login_screen.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/dashboard/presentation/pages/main_shell_screen.dart';
import 'features/dashboard/presentation/providers/dashboard_providers.dart';
import 'features/splash/presentation/pages/splash_screen.dart';
import 'features/student_portal/presentation/pages/student_portal_screen.dart';
import 'features/students/presentation/providers/student_directory_providers.dart';
import 'features/students/presentation/providers/student_providers.dart';

/// Root Material 3 application widget for Advisight.
class AdvisightApp extends ConsumerStatefulWidget {
  const AdvisightApp({super.key, this.initError, this.skipSplash = false});

  final String? initError;
  final bool skipSplash;

  @override
  ConsumerState<AdvisightApp> createState() => _AdvisightAppState();
}

class _AdvisightAppState extends ConsumerState<AdvisightApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(() {
      if (mounted) {
        ref.read(loginTimeoutProvider.notifier).initializeAndCheckStartup();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(loginTimeoutProvider.notifier).handleAppLifecycleChange(state);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      initialRoute: RouteConstants.splash,
      onGenerateRoute: (settings) {
        return switch (settings.name) {
          RouteConstants.login => MaterialPageRoute<void>(
            builder: (_) => const LoginScreen(),
            settings: settings,
          ),
          RouteConstants.home => MaterialPageRoute<void>(
            builder: (_) => const MainShellScreen(),
            settings: settings,
          ),
          RouteConstants.splash || _ => MaterialPageRoute<void>(
            builder: (_) => widget.initError != null
                ? _ConfigurationErrorScreen(message: widget.initError!)
                : _SplashAndAuthGate(skipSplash: widget.skipSplash),
            settings: settings,
          ),
        };
      },
    );
  }
}

class _SplashAndAuthGate extends StatefulWidget {
  const _SplashAndAuthGate({required this.skipSplash});

  final bool skipSplash;

  @override
  State<_SplashAndAuthGate> createState() => _SplashAndAuthGateState();
}

class _SplashAndAuthGateState extends State<_SplashAndAuthGate> {
  late bool _splashDone = widget.skipSplash;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: !_splashDone
          ? SplashScreen(
              key: const ValueKey('splash'),
              onFinished: () {
                if (mounted) {
                  setState(() => _splashDone = true);
                }
              },
            )
          : const AuthGate(key: ValueKey('auth-gate')),
    );
  }
}

/// Switches automatically between [LoginScreen] and [MainShellScreen] based on
/// Supabase authentication state.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  void _resetSessionState(WidgetRef ref) {
    ref.invalidate(shellTabIndexProvider);
    ref.invalidate(studentListFilterIntentProvider);
    ref.invalidate(studentSearchQueryProvider);
    ref.invalidate(studentDirectoryFilterProvider);
    ref.invalidate(selectedStudentIdProvider);
    ref.invalidate(pdfExportControllerProvider);
    ref.invalidate(studentAcademicProfilesProvider);
    ref.invalidate(dashboardFuzzyBatchProvider);
    ref.invalidate(paRegistrationControllerProvider);
    ref.invalidate(advisorStatusControllerProvider);
    ref.invalidate(studentPasswordControllerProvider);
    ref.invalidate(adminAdvisorsListProvider);
    ref.invalidate(adminUnlinkedRespondentsProvider);
    ref.invalidate(adminLinkedStudentsProvider);
    ref.invalidate(adminAssignmentCandidatesProvider);
    ref.invalidate(adminAssignmentHistoryProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<bool>>(authSessionStreamProvider, (previous, next) {
      final wasSignedIn = previous?.value == true;
      final isSignedIn = next.value == true;
      if (!wasSignedIn && isSignedIn) {
        ref.read(loginTimeoutProvider.notifier).onSignedIn();
      } else if (wasSignedIn && !isSignedIn) {
        ref.read(loginTimeoutProvider.notifier).onSignedOut();
        _resetSessionState(ref);
        if (context.mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    });

    ref.listen<AsyncValue<AdvisorProfile?>>(currentAdvisorProvider, (
      previous,
      next,
    ) {
      final prevId = previous?.value?.id;
      final nextId = next.value?.id;
      if (prevId != null && nextId != prevId) {
        _resetSessionState(ref);
      }
    });

    final authState = ref.watch(authSessionStreamProvider);
    return authState.when(
      data: (isAuthenticated) {
        if (!isAuthenticated) {
          return const LoginScreen();
        }
        final profileAsync = ref.watch(currentAdvisorProvider);
        return profileAsync.when(
          data: (profile) {
            if (profile == null || profile.isUnsupportedRole) {
              return Scaffold(
                body: ErrorStateView(
                  icon: Icons.lock_outline_rounded,
                  title: 'Akses Akademiku Ditolak',
                  message: profile == null
                      ? 'Profil akun tidak ditemukan atau tidak memiliki otorisasi.'
                      : AppConstants.unsupportedRoleRejectedMessage,
                  retryLabel: 'Keluar',
                  onRetry: () => ref.read(signOutAdvisorUseCaseProvider).call(),
                ),
              );
            }
            if (profile.isAdvisor && !profile.isApprovedAdvisor) {
              return AdvisorRegistrationStatusScreen(profile: profile);
            }
            if (profile.isStudent) {
              return StudentPortalShellScreen(profile: profile);
            }
            return const MainShellScreen();
          },
          loading: () => const Scaffold(
            body: LoadingStateView(message: 'Memeriksa profil dan otorisasi...'),
          ),
          error: (err, _) => Scaffold(
            body: ErrorStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Gagal Memuat Profil Akun',
              message: err.toString(),
              retryLabel: 'Keluar',
              onRetry: () => ref.read(signOutAdvisorUseCaseProvider).call(),
            ),
          ),
        );
      },
      loading: () => const Scaffold(
        body: LoadingStateView(message: 'Memeriksa sesi pengguna...'),
      ),
      error: (err, _) => Scaffold(
        body: ErrorStateView(
          title: 'Kesalahan Autentikasi',
          message: err.toString(),
          onRetry: () => ref.invalidate(authSessionStreamProvider),
        ),
      ),
    );
  }
}

class _ConfigurationErrorScreen extends StatelessWidget {
  const _ConfigurationErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppConstants.appName)),
      body: ErrorStateView(
        icon: Icons.settings_suggest_outlined,
        title: 'Konfigurasi Supabase Diperlukan',
        message: message,
      ),
    );
  }
}
