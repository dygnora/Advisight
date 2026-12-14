import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_environment_config.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/validators/app_validators.dart';
import '../../../../core/widgets/advisight_brand_mark.dart';
import '../../../../core/widgets/status_badge.dart';
import '../providers/auth_providers.dart';

/// Exclusive authentication screen for Academic Advisors (Dosen PA).
///
/// Does not provide student login, registration, or NIM-based lookup.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  late final AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await ref
        .read(loginControllerProvider.notifier)
        .signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final loginState = ref.watch(loginControllerProvider);
    final envConfig = ref.watch(appEnvironmentConfigProvider);
    final theme = Theme.of(context);
    final colors = context.advisightColors;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          _AnimatedEdTechBackdrop(controller: _bgController, isDark: isDark),
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  top: 8,
                  right: 12,
                  child: Semantics(
                    label: isDark
                        ? 'Ubah ke mode terang'
                        : 'Ubah ke mode gelap',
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
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 16 * (1 - value)),
                            child: child,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AdvisightBrandMark(iconSize: 40),
                            const SizedBox(height: 12),
                            StatusBadge(
                              label: envConfig.environment.label,
                              color: envConfig.isDevelopment
                                  ? colors.incompleteWarning
                                  : colors.brandSecondary,
                              icon: envConfig.isDevelopment
                                  ? Icons.developer_mode_outlined
                                  : Icons.verified_user_outlined,
                            ),
                            const SizedBox(height: 20),
                            Card(
                              elevation: isDark ? 4 : 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(color: colors.cardBorder),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Masuk Dosen Pembimbing Akademik',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Akses khusus Dosen PA menggunakan akun terdaftar untuk analisis dan pendampingan akademik.',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                      ),
                                      const SizedBox(height: 20),
                                      if (loginState.errorMessage != null) ...[
                                        Semantics(
                                          liveRegion: true,
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: theme
                                                  .colorScheme
                                                  .errorContainer,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.error_outline_rounded,
                                                  size: 18,
                                                  color: theme
                                                      .colorScheme
                                                      .onErrorContainer,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    loginState.errorMessage!,
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: theme
                                                              .colorScheme
                                                              .onErrorContainer,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                      ],
                                      TextFormField(
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.email,
                                        ],
                                        onChanged: (_) => ref
                                            .read(
                                              loginControllerProvider.notifier,
                                            )
                                            .clearError(),
                                        validator: AppValidators.email,
                                        decoration: const InputDecoration(
                                          labelText: 'Email Dosen PA',
                                          hintText: 'nama@kampus.ac.id',
                                          prefixIcon: Icon(
                                            Icons.email_outlined,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        onChanged: (_) => ref
                                            .read(
                                              loginControllerProvider.notifier,
                                            )
                                            .clearError(),
                                        onFieldSubmitted: (_) => _submit(),
                                        validator: AppValidators.password,
                                        decoration: InputDecoration(
                                          labelText: 'Kata Sandi',
                                          prefixIcon: const Icon(
                                            Icons.lock_outline,
                                          ),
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
                                                    : Icons
                                                          .visibility_off_outlined,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      FilledButton.icon(
                                        onPressed: loginState.isLoading
                                            ? null
                                            : _submit,
                                        icon: loginState.isLoading
                                            ? const SizedBox(
                                                height: 18,
                                                width: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Icon(Icons.login_rounded),
                                        label: Text(
                                          loginState.isLoading
                                              ? 'Memverifikasi...'
                                              : 'Masuk sebagai Dosen PA',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Platform Pendukung Keputusan Pembimbing Akademik\nKeputusan pendampingan tetap berada pada Dosen PA.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingIconSpec {
  const _FloatingIconSpec({
    required this.icon,
    required this.xFactor,
    required this.yFactor,
    required this.size,
    required this.phase,
    required this.drift,
  });

  final IconData icon;
  final double xFactor;
  final double yFactor;
  final double size;
  final double phase;
  final double drift;
}

class _AnimatedEdTechBackdrop extends StatelessWidget {
  const _AnimatedEdTechBackdrop({
    required this.controller,
    required this.isDark,
  });

  final AnimationController controller;
  final bool isDark;

  static const _specs = [
    _FloatingIconSpec(
      icon: Icons.school_outlined,
      xFactor: 0.12,
      yFactor: 0.14,
      size: 42,
      phase: 0.0,
      drift: 14,
    ),
    _FloatingIconSpec(
      icon: Icons.analytics_outlined,
      xFactor: 0.82,
      yFactor: 0.18,
      size: 38,
      phase: 1.4,
      drift: 12,
    ),
    _FloatingIconSpec(
      icon: Icons.psychology_outlined,
      xFactor: 0.16,
      yFactor: 0.78,
      size: 40,
      phase: 2.6,
      drift: 16,
    ),
    _FloatingIconSpec(
      icon: Icons.auto_graph_rounded,
      xFactor: 0.84,
      yFactor: 0.76,
      size: 44,
      phase: 3.8,
      drift: 14,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gradientColors = isDark
        ? const [Color(0xFF0B1220), Color(0xFF132642), Color(0xFF0B1220)]
        : const [Color(0xFFF6F8FB), Color(0xFFE7EFF9), Color(0xFFF0FDFA)];

    final iconColor = isDark
        ? const Color(0xFF5EEAD4).withValues(alpha: 0.08)
        : const Color(0xFF1E3A5F).withValues(alpha: 0.07);

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradientColors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final t = controller.value * 2 * math.pi;
                return Stack(
                  children: _specs.map((spec) {
                    final dx = math.sin(t + spec.phase) * spec.drift;
                    final dy = math.cos(t + spec.phase) * spec.drift;
                    return Positioned(
                      left: constraints.maxWidth * spec.xFactor + dx,
                      top: constraints.maxHeight * spec.yFactor + dy,
                      child: Icon(spec.icon, size: spec.size, color: iconColor),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
