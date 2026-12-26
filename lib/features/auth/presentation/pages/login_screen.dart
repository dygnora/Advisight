import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/security/login_timeout_provider.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/validators/app_validators.dart';
import '../../../../core/widgets/advisight_brand_mark.dart';
import '../providers/auth_providers.dart';
import 'pa_registration_screen.dart';

/// Authentication screen for Advisight supporting:
/// - Admin & Dosen PA login via Email + Password (plus PA self-registration)
/// - Mahasiswa login via NIM + Password (awal menggunakan NIM)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const String _kRememberEnabledKey =
      'advisight_remember_identifier_enabled_v1';
  static const String _kRememberedEmailKey = 'advisight_remembered_email_v1';
  static const String _kRememberedNimKey = 'advisight_remembered_nim_v1';

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _nimController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isStudentMode = false;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _loadRememberedCredentials();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _nimController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_kRememberEnabledKey) ?? false;
      final savedEmail = prefs.getString(_kRememberedEmailKey) ?? '';
      final savedNim = prefs.getString(_kRememberedNimKey) ?? '';
      if (!mounted) return;
      setState(() {
        _rememberMe = enabled;
        if (enabled &&
            _emailController.text.isEmpty &&
            savedEmail.trim().isNotEmpty) {
          _emailController.text = savedEmail.trim();
        }
        if (enabled &&
            _nimController.text.isEmpty &&
            savedNim.trim().isNotEmpty) {
          _nimController.text = savedNim.trim();
        }
      });
    } catch (_) {
      // Abaikan jika penyimpanan lokal belum tersedia di environment uji tertentu.
    }
  }

  Future<void> _onRememberMeChanged(bool value) async {
    setState(() => _rememberMe = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kRememberEnabledKey, value);
      if (!value) {
        await prefs.remove(_kRememberedEmailKey);
        await prefs.remove(_kRememberedNimKey);
      }
    } catch (_) {
      // Abaikan error penyimpanan lokal.
    }
  }

  Future<void> _persistRememberedAfterLogin({required bool isStudent}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kRememberEnabledKey, _rememberMe);
      if (!_rememberMe) {
        await prefs.remove(_kRememberedEmailKey);
        await prefs.remove(_kRememberedNimKey);
        return;
      }
      if (isStudent) {
        final nim = _nimController.text.trim();
        if (nim.isNotEmpty) {
          await prefs.setString(_kRememberedNimKey, nim);
        }
      } else {
        final email = _emailController.text.trim();
        if (email.isNotEmpty) {
          await prefs.setString(_kRememberedEmailKey, email);
        }
      }
    } catch (_) {
      // Abaikan error penyimpanan lokal.
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    ref.read(loginTimeoutProvider.notifier).clearExpiredNotice();
    final notifier = ref.read(loginControllerProvider.notifier);
    final isStudent = _isStudentMode;
    final bool ok;
    if (isStudent) {
      ok = await notifier.signInStudentWithNim(
        nim: _nimController.text,
        password: _passwordController.text,
      );
    } else {
      ok = await notifier.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
    if (ok) {
      await _persistRememberedAfterLogin(isStudent: isStudent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginControllerProvider);
    final timeoutNotice = ref.watch(
      loginTimeoutProvider.select((s) => s.expiredNoticeMessage),
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 8,
              right: 12,
              child: Semantics(
                label: isDark ? 'Ubah ke mode terang' : 'Ubah ke mode gelap',
                button: true,
                child: IconButton.filledTonal(
                  tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
                  onPressed: () =>
                      ref.read(themeModeProvider.notifier).toggle(),
                  icon: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                ),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppConstants.maxFormWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AdvisightBrandMark(iconSize: 38),
                      const SizedBox(height: 20),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(color: colors.cardBorder),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Masuk ke Akademiku',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _isStudentMode
                                      ? 'Masuk menggunakan NIM yang telah diaktivasi Admin. Saat login pertama kali, kata sandi awal adalah NIM Anda.'
                                      : 'Masuk menggunakan akun Admin atau Dosen Pembimbing Akademik (PA).',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                SegmentedButton<bool>(
                                  segments: const [
                                    ButtonSegment<bool>(
                                      value: false,
                                      icon: Icon(Icons.badge_outlined),
                                      label: Text('Admin / PA'),
                                    ),
                                    ButtonSegment<bool>(
                                      value: true,
                                      icon: Icon(Icons.school_outlined),
                                      label: Text('Mahasiswa (NIM)'),
                                    ),
                                  ],
                                  selected: {_isStudentMode},
                                  onSelectionChanged: loginState.isLoading
                                      ? null
                                      : (selection) {
                                          ref
                                              .read(
                                                loginControllerProvider
                                                    .notifier,
                                              )
                                              .clearError();
                                          setState(() {
                                            _isStudentMode = selection.first;
                                          });
                                        },
                                ),
                                const SizedBox(height: 18),
                                if (timeoutNotice != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: colors.cardBorder,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.timer_off_outlined,
                                          size: 18,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            timeoutNotice,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: scheme.onSurface,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                if (loginState.errorMessage != null) ...[
                                  Semantics(
                                    liveRegion: true,
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: scheme.errorContainer,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: scheme.error.withValues(
                                            alpha: 0.45,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.error_outline_rounded,
                                            size: 18,
                                            color: scheme.onErrorContainer,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              loginState.errorMessage!,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onErrorContainer,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                if (_isStudentMode)
                                  TextFormField(
                                    controller: _nimController,
                                    keyboardType: TextInputType.text,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [
                                      AutofillHints.username,
                                    ],
                                    onChanged: (_) => ref
                                        .read(loginControllerProvider.notifier)
                                        .clearError(),
                                    validator: AppValidators.studentNim,
                                    decoration: const InputDecoration(
                                      labelText: 'NIM Mahasiswa',
                                      hintText: 'Contoh: 1124160148',
                                      prefixIcon: Icon(Icons.numbers_rounded),
                                    ),
                                  )
                                else
                                  TextFormField(
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    onChanged: (_) => ref
                                        .read(loginControllerProvider.notifier)
                                        .clearError(),
                                    validator: AppValidators.email,
                                    decoration: const InputDecoration(
                                      labelText: 'Email Akun',
                                      hintText: 'nama@kampus.ac.id',
                                      prefixIcon: Icon(Icons.email_outlined),
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onChanged: (_) => ref
                                      .read(loginControllerProvider.notifier)
                                      .clearError(),
                                  onFieldSubmitted: (_) => _submit(),
                                  validator: _isStudentMode
                                      ? AppValidators.studentLoginPassword
                                      : AppValidators.password,
                                  decoration: InputDecoration(
                                    labelText: 'Kata Sandi',
                                    hintText: _isStudentMode
                                        ? 'Password awal sama dengan NIM Anda'
                                        : null,
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: Semantics(
                                      label: _obscurePassword
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      button: true,
                                      child: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Tampilkan kata sandi'
                                            : 'Sembunyikan kata sandi',
                                        onPressed: () {
                                          setState(() {
                                            _obscurePassword =
                                                !_obscurePassword;
                                          });
                                        },
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  dense: true,
                                  value: _rememberMe,
                                  onChanged: loginState.isLoading
                                      ? null
                                      : (val) =>
                                          _onRememberMeChanged(val ?? false),
                                  title: Text(
                                    'Ingatkan Saya',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    _isStudentMode
                                        ? 'Simpan NIM untuk masuk berikutnya (kata sandi tetap diisi).'
                                        : 'Simpan email untuk masuk berikutnya (kata sandi tetap diisi).',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: loginState.isLoading
                                      ? null
                                      : _submit,
                                  icon: loginState.isLoading
                                      ? SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: scheme.onPrimary,
                                          ),
                                        )
                                      : const Icon(Icons.login_rounded),
                                  label: Text(
                                    loginState.isLoading
                                        ? 'Memverifikasi...'
                                        : 'Masuk',
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (!_isStudentMode) ...[
                                  OutlinedButton.icon(
                                    onPressed: loginState.isLoading
                                        ? null
                                        : () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    const PaRegistrationScreen(),
                                              ),
                                            );
                                          },
                                    icon: const Icon(
                                      Icons.person_add_alt_1_outlined,
                                    ),
                                    label: const Text('Daftar sebagai Dosen PA'),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                Text(
                                  _isStudentMode
                                      ? 'Belum bisa masuk? Hubungi Admin Akademiku untuk mengaktivasi akun NIM Anda.'
                                      : 'Akun Mahasiswa diaktivasi Admin berdasarkan data responden AkademikQ.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Sistem Pendukung Keputusan Pembimbing Akademik\nKeputusan pendampingan tetap berada pada Dosen PA.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
