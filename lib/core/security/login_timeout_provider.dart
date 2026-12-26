import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/presentation/providers/auth_providers.dart';

const String _kTimeoutEnabledKey = 'advisight_login_timeout_enabled_v1';
const String _kTimeoutMinutesKey = 'advisight_login_timeout_minutes_v1';
const String _kLastBackgroundAtMsKey = 'advisight_last_background_at_ms_v1';

const int defaultLoginTimeoutMinutes = 30;
const int minLoginTimeoutMinutes = 1;
const int maxLoginTimeoutMinutes = 1440;

/// Clock provider for deterministic testing of background/close timeout durations.
final appClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Formats minutes concisely in Indonesian (e.g. `30 menit`, `1 jam`, `1 jam 30 menit`).
String formatTimeoutDurationLabel(int minutes) {
  final safe = minutes.clamp(minLoginTimeoutMinutes, maxLoginTimeoutMinutes);
  if (safe < 60) {
    return '$safe menit';
  }
  final hours = safe ~/ 60;
  final rem = safe % 60;
  if (rem == 0) {
    return '$hours jam';
  }
  return '$hours jam $rem menit';
}

class LoginTimeoutSettings {
  const LoginTimeoutSettings({
    this.enabled = true,
    this.timeoutMinutes = defaultLoginTimeoutMinutes,
    this.isLoaded = false,
    this.expiredNoticeMessage,
  });

  final bool enabled;
  final int timeoutMinutes;
  final bool isLoaded;
  final String? expiredNoticeMessage;

  LoginTimeoutSettings copyWith({
    bool? enabled,
    int? timeoutMinutes,
    bool? isLoaded,
    String? expiredNoticeMessage,
    bool clearExpiredNotice = false,
  }) {
    return LoginTimeoutSettings(
      enabled: enabled ?? this.enabled,
      timeoutMinutes: timeoutMinutes ?? this.timeoutMinutes,
      isLoaded: isLoaded ?? this.isLoaded,
      expiredNoticeMessage: clearExpiredNotice
          ? null
          : (expiredNoticeMessage ?? this.expiredNoticeMessage),
    );
  }
}

/// Persists configurable auto-logout-after-close settings and evaluates elapsed
/// background/closed duration on app startup and resume.
class LoginTimeoutController extends Notifier<LoginTimeoutSettings> {
  Future<void>? _loadFuture;
  bool _isEvaluatingTimeout = false;

  @override
  LoginTimeoutSettings build() => const LoginTimeoutSettings();

  Future<SharedPreferences?> _getPrefsSafely() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> _ensureLoaded() {
    return _loadFuture ??= _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await _getPrefsSafely();
    if (prefs == null) {
      state = state.copyWith(isLoaded: true);
      return;
    }

    final enabled = prefs.getBool(_kTimeoutEnabledKey) ?? true;
    final storedMinutes =
        prefs.getInt(_kTimeoutMinutesKey) ?? defaultLoginTimeoutMinutes;
    final clampedMinutes = storedMinutes.clamp(
      minLoginTimeoutMinutes,
      maxLoginTimeoutMinutes,
    );

    state = state.copyWith(
      enabled: enabled,
      timeoutMinutes: clampedMinutes,
      isLoaded: true,
    );
  }

  /// Evaluates on cold start whether a previous background/close timestamp
  /// exceeded the configured timeout, signing out automatically if expired.
  Future<void> initializeAndCheckStartup() async {
    await _ensureLoaded();
    await _evaluateElapsedAndLogoutIfExpired();
  }

  Future<void> setEnabled(bool enabled) async {
    await _ensureLoaded();
    state = state.copyWith(enabled: enabled);
    final prefs = await _getPrefsSafely();
    if (prefs != null) {
      await prefs.setBool(_kTimeoutEnabledKey, enabled);
      await prefs.remove(_kLastBackgroundAtMsKey);
    }
  }

  Future<void> setTimeoutMinutes(int minutes) async {
    await _ensureLoaded();
    final clamped = minutes.clamp(
      minLoginTimeoutMinutes,
      maxLoginTimeoutMinutes,
    );
    state = state.copyWith(timeoutMinutes: clamped);
    final prefs = await _getPrefsSafely();
    if (prefs != null) {
      await prefs.setInt(_kTimeoutMinutesKey, clamped);
    }
  }

  Future<void> handleAppLifecycleChange(AppLifecycleState lifecycleState) async {
    await _ensureLoaded();
    switch (lifecycleState) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        await _recordBackgroundTimestampIfNeeded();
      case AppLifecycleState.resumed:
        await _evaluateElapsedAndLogoutIfExpired();
      case AppLifecycleState.inactive:
        break;
    }
  }

  Future<void> onSignedIn() async {
    await _ensureLoaded();
    state = state.copyWith(clearExpiredNotice: true);
    final prefs = await _getPrefsSafely();
    await prefs?.remove(_kLastBackgroundAtMsKey);
  }

  Future<void> onSignedOut() async {
    final prefs = await _getPrefsSafely();
    await prefs?.remove(_kLastBackgroundAtMsKey);
  }

  void clearExpiredNotice() {
    if (state.expiredNoticeMessage != null) {
      state = state.copyWith(clearExpiredNotice: true);
    }
  }

  Future<void> _recordBackgroundTimestampIfNeeded() async {
    if (!state.enabled) return;
    final authRepo = ref.read(authRepositoryProvider);
    if (!authRepo.isAuthenticated) return;

    final prefs = await _getPrefsSafely();
    if (prefs == null) return;

    // Preserve earliest background timestamp when paused -> hidden -> detached fire sequentially.
    if (prefs.containsKey(_kLastBackgroundAtMsKey)) return;

    final nowMs = ref.read(appClockProvider)().millisecondsSinceEpoch;
    await prefs.setInt(_kLastBackgroundAtMsKey, nowMs);
  }

  Future<void> _evaluateElapsedAndLogoutIfExpired() async {
    if (_isEvaluatingTimeout) return;
    _isEvaluatingTimeout = true;
    try {
      final prefs = await _getPrefsSafely();
      if (prefs == null) return;

      final lastMs = prefs.getInt(_kLastBackgroundAtMsKey);
      if (lastMs == null) return;

      // Always clear timestamp once evaluated in foreground so active sessions don't expire prematurely.
      await prefs.remove(_kLastBackgroundAtMsKey);

      final authRepo = ref.read(authRepositoryProvider);
      if (!state.enabled || !authRepo.isAuthenticated) {
        return;
      }

      final nowMs = ref.read(appClockProvider)().millisecondsSinceEpoch;
      final elapsedMs = nowMs - lastMs;
      final timeoutMs = state.timeoutMinutes * 60 * 1000;

      if (elapsedMs >= timeoutMs) {
        final formatted = formatTimeoutDurationLabel(state.timeoutMinutes);
        try {
          await ref.read(signOutAdvisorUseCaseProvider).call();
        } catch (_) {
          // Best-effort signOut; keep UI notice consistent if session invalidated.
        }
        state = state.copyWith(
          expiredNoticeMessage:
              'Sesi berakhir otomatis karena aplikasi ditutup lebih dari $formatted.',
        );
      }
    } finally {
      _isEvaluatingTimeout = false;
    }
  }
}

final loginTimeoutProvider =
    NotifierProvider<LoginTimeoutController, LoginTimeoutSettings>(
      LoginTimeoutController.new,
    );
