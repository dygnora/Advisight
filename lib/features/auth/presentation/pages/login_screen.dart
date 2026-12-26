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

/// Unified authentication screen for Akademiku supporting all three roles
/// (`admin`, `advisor`, `student`) through a single identifier + password form.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  static const String _kRememberEnabledKey =
      'advisight_remember_identifier_enabled_v1';
  static const String _kRememberedIdentifierKey =
      'advisight_remembered_identifier_v1';
  static const String _kRememberedEmailKey = 'advisight_remembered_email_v1';
  static const String _kRememberedNimKey = 'advisight_remembered_nim_v1';

  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AnimationController _entranceController;
  late final AnimationController _ambientController;

  // Entrance tracks
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _haloScale;
  late final Animation<double> _haloOpacity;
  late final Animation<double> _headerFade;
  late final Animation<Offset> _headerSlide;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;
  late final Animation<double> _cardScale;
  late final Animation<double> _welcomeFade;
  late final Animation<Offset> _welcomeSlide;
  late final Animation<double> _idFieldFade;
  late final Animation<Offset> _idFieldSlide;
  late final Animation<double> _pwdFieldFade;
  late final Animation<Offset> _pwdFieldSlide;
  late final Animation<double> _ctaFade;
  late final Animation<Offset> _ctaSlide;
  late final Animation<double> _shimmerProgress;

  // Ambient tracks
  late final Animation<double> _ambientFade;
  late final Animation<Offset> _orbTopOffset;
  late final Animation<Offset> _orbBottomOffset;
  late final Animation<double> _orbScale;

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _isSubmitPressed = false;
  bool _animationsInitialized = false;
  String _identifierText = '';

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );

    _logoFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.40, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.52, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
      ),
    );
    _haloScale = Tween<double>(begin: 0.60, end: 1.45).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.02, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _haloOpacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.36), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.36, end: 0.0), weight: 65),
    ]).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.02, 0.66),
      ),
    );

    _headerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.10, 0.52, curve: Curves.easeOut),
    );
    _headerSlide = Tween<Offset>(
      begin: const Offset(0, 0.42),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.10, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _cardFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.06, 0.55, curve: Curves.easeOut),
    );
    _cardSlide = Tween<Offset>(
      begin: const Offset(0, 0.07),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.06, 0.60, curve: Curves.easeOutCubic),
      ),
    );
    _cardScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.06, 0.60, curve: Curves.easeOutCubic),
      ),
    );

    _welcomeFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.15, 0.58, curve: Curves.easeOut),
    );
    _welcomeSlide = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.15, 0.60, curve: Curves.easeOutCubic),
      ),
    );

    _idFieldFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.22, 0.68, curve: Curves.easeOut),
    );
    _idFieldSlide = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.22, 0.68, curve: Curves.easeOutCubic),
      ),
    );

    _pwdFieldFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.30, 0.78, curve: Curves.easeOut),
    );
    _pwdFieldSlide = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.30, 0.78, curve: Curves.easeOutCubic),
      ),
    );

    _ctaFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.38, 0.90, curve: Curves.easeOut),
    );
    _ctaSlide = Tween<Offset>(
      begin: const Offset(0, 0.16),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.38, 0.90, curve: Curves.easeOutCubic),
      ),
    );

    _shimmerProgress = Tween<double>(begin: -0.6, end: 1.6).animate(
      CurvedAnimation(
        parent: _ambientController,
        curve: const Interval(0.35, 0.85, curve: Curves.easeInOutCubic),
      ),
    );

    _ambientFade = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 25),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 75),
    ]).animate(_ambientController);

    _orbTopOffset = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(40, -35),
          end: const Offset(-14, 16),
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(-14, 16),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 45,
      ),
    ]).animate(_ambientController);

    _orbBottomOffset = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(-40, 35),
          end: const Offset(16, -14),
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: const Offset(16, -14),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 45,
      ),
    ]).animate(_ambientController);

    _orbScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.72,
          end: 1.10,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.10,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 45,
      ),
    ]).animate(_ambientController);

    _loadRememberedCredentials();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_animationsInitialized) {
      _animationsInitialized = true;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (reduceMotion) {
        _entranceController.value = 1.0;
        _ambientController.value = 1.0;
      } else {
        _entranceController.forward();
        _ambientController.forward();
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _ambientController.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_kRememberEnabledKey) ?? false;
      final savedIdentifier = prefs.getString(_kRememberedIdentifierKey) ?? '';
      final fallbackEmail = prefs.getString(_kRememberedEmailKey) ?? '';
      final fallbackNim = prefs.getString(_kRememberedNimKey) ?? '';
      final resolved = savedIdentifier.trim().isNotEmpty
          ? savedIdentifier.trim()
          : (fallbackEmail.trim().isNotEmpty
                ? fallbackEmail.trim()
                : fallbackNim.trim());

      if (!mounted) return;
      setState(() {
        _rememberMe = enabled;
        if (enabled &&
            _identifierController.text.isEmpty &&
            resolved.isNotEmpty) {
          _identifierController.text = resolved;
          _identifierText = resolved;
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
        await prefs.remove(_kRememberedIdentifierKey);
        await prefs.remove(_kRememberedEmailKey);
        await prefs.remove(_kRememberedNimKey);
      }
    } catch (_) {
      // Abaikan error penyimpanan lokal.
    }
  }

  Future<void> _persistRememberedAfterLogin(String identifier) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kRememberEnabledKey, _rememberMe);
      if (!_rememberMe) {
        await prefs.remove(_kRememberedIdentifierKey);
        await prefs.remove(_kRememberedEmailKey);
        await prefs.remove(_kRememberedNimKey);
        return;
      }
      final trimmed = identifier.trim();
      if (trimmed.isNotEmpty) {
        await prefs.setString(_kRememberedIdentifierKey, trimmed);
      }
    } catch (_) {
      // Abaikan error penyimpanan lokal.
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    ref.read(loginTimeoutProvider.notifier).clearExpiredNotice();
    final identifier = _identifierController.text;
    final ok = await ref
        .read(loginControllerProvider.notifier)
        .signInWithIdentifier(
          identifier: identifier,
          password: _passwordController.text,
        );
    if (ok) {
      await _persistRememberedAfterLogin(identifier);
    }
  }

  Widget _buildAnimatedSection({
    required Animation<double> fade,
    required Animation<Offset> slide,
    required Widget child,
  }) {
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }

  Icon _resolveIdentifierIcon() {
    final trimmed = _identifierText.trim();
    if (trimmed.contains('@')) {
      return const Icon(
        Icons.alternate_email_rounded,
        key: ValueKey('email'),
      );
    }
    if (trimmed.isNotEmpty) {
      return const Icon(Icons.badge_outlined, key: ValueKey('nim'));
    }
    return const Icon(
      Icons.person_outline_rounded,
      key: ValueKey('empty'),
    );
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            // Visible, calm kinetic ambient background orbs + orbital ring
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _ambientController,
                  builder: (context, _) {
                    return FadeTransition(
                      opacity: _ambientFade,
                      child: Stack(
                        children: [
                          Positioned(
                            top: -95,
                            right: -75,
                            child: Transform.translate(
                              offset: _orbTopOffset.value,
                              child: Transform.scale(
                                scale: _orbScale.value,
                                child: Container(
                                  width: 260,
                                  height: 260,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        scheme.primary.withValues(
                                          alpha: isDark ? 0.14 : 0.08,
                                        ),
                                        scheme.primary.withValues(alpha: 0.0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -40,
                            right: -25,
                            child: Transform.translate(
                              offset: _orbTopOffset.value * 0.6,
                              child: Transform.scale(
                                scale: _orbScale.value,
                                child: Container(
                                  width: 190,
                                  height: 190,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: scheme.primary.withValues(
                                        alpha: isDark ? 0.12 : 0.07,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -110,
                            left: -85,
                            child: Transform.translate(
                              offset: _orbBottomOffset.value,
                              child: Transform.scale(
                                scale: _orbScale.value,
                                child: Container(
                                  width: 290,
                                  height: 290,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        colors.brandSecondary.withValues(
                                          alpha: isDark ? 0.12 : 0.07,
                                        ),
                                        colors.brandSecondary.withValues(
                                          alpha: 0.0,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            // Theme switcher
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
                  vertical: 16,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppConstants.maxFormWidth,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // A. Hero Logo with Halo Pulse + Pop Scale
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          if (!reduceMotion)
                            AnimatedBuilder(
                              animation: _entranceController,
                              builder: (context, _) => Transform.scale(
                                scale: _haloScale.value,
                                child: Opacity(
                                  opacity: _haloOpacity.value,
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: scheme.primary,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          FadeTransition(
                            opacity: _logoFade,
                            child: ScaleTransition(
                              scale: _logoScale,
                              child: const AdvisightBrandMark(
                                iconSize: 32,
                                showWordmark: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildAnimatedSection(
                        fade: _headerFade,
                        slide: _headerSlide,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppConstants.appName,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                                color: scheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppConstants.appTagline,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // B. Unified Card with Cascading Field Reveals
                      FadeTransition(
                        opacity: _cardFade,
                        child: SlideTransition(
                          position: _cardSlide,
                          child: ScaleTransition(
                            scale: _cardScale,
                            child: Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(color: colors.cardBorder),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  20,
                                  20,
                                  18,
                                ),
                                child: Form(
                                  key: _formKey,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildAnimatedSection(
                                        fade: _welcomeFade,
                                        slide: _welcomeSlide,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Selamat Datang di Akademiku',
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Masuk untuk melanjutkan.',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      if (timeoutNotice != null) ...[
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: colors.surfaceSubtle,
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: scheme.onSurface,
                                                        fontWeight:
                                                            FontWeight.w500,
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
                                              borderRadius:
                                                  BorderRadius.circular(12),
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
                                                  color:
                                                      scheme.onErrorContainer,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    loginState.errorMessage!,
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: scheme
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
                                      _buildAnimatedSection(
                                        fade: _idFieldFade,
                                        slide: _idFieldSlide,
                                        child: TextFormField(
                                          controller: _identifierController,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autofillHints: const [
                                            AutofillHints.username,
                                            AutofillHints.email,
                                          ],
                                          onChanged: (val) {
                                            ref
                                                .read(
                                                  loginControllerProvider
                                                      .notifier,
                                                )
                                                .clearError();
                                            setState(
                                              () => _identifierText = val,
                                            );
                                          },
                                          validator:
                                              AppValidators.loginIdentifier,
                                          decoration: InputDecoration(
                                            labelText: 'Email atau NIM',
                                            hintText: 'Masukkan email atau NIM',
                                            prefixIcon: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              transitionBuilder: (child, anim) =>
                                                  ScaleTransition(
                                                    scale: anim,
                                                    child: FadeTransition(
                                                      opacity: anim,
                                                      child: child,
                                                    ),
                                                  ),
                                              child: _resolveIdentifierIcon(),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      _buildAnimatedSection(
                                        fade: _pwdFieldFade,
                                        slide: _pwdFieldSlide,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            TextFormField(
                                              controller: _passwordController,
                                              obscureText: _obscurePassword,
                                              textInputAction:
                                                  TextInputAction.done,
                                              autofillHints: const [
                                                AutofillHints.password,
                                              ],
                                              onChanged: (_) => ref
                                                  .read(
                                                    loginControllerProvider
                                                        .notifier,
                                                  )
                                                  .clearError(),
                                              onFieldSubmitted: (_) =>
                                                  _submit(),
                                              validator: AppValidators
                                                  .unifiedLoginPassword,
                                              decoration: InputDecoration(
                                                labelText: 'Kata Sandi',
                                                hintText: 'Masukkan kata sandi',
                                                prefixIcon: const Icon(
                                                  Icons.lock_outline_rounded,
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
                                                    icon: AnimatedSwitcher(
                                                      duration: const Duration(
                                                        milliseconds: 180,
                                                      ),
                                                      child: Icon(
                                                        _obscurePassword
                                                            ? Icons
                                                                  .visibility_outlined
                                                            : Icons
                                                                  .visibility_off_outlined,
                                                        key: ValueKey(
                                                          _obscurePassword,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              onTap: loginState.isLoading
                                                  ? null
                                                  : () => _onRememberMeChanged(
                                                      !_rememberMe,
                                                    ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 4,
                                                    ),
                                                child: Row(
                                                  children: [
                                                    SizedBox(
                                                      width: 24,
                                                      height: 24,
                                                      child: Checkbox(
                                                        value: _rememberMe,
                                                        onChanged:
                                                            loginState.isLoading
                                                            ? null
                                                            : (val) =>
                                                                  _onRememberMeChanged(
                                                                    val ??
                                                                        false,
                                                                  ),
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'Ingat Saya',
                                                        style: theme
                                                            .textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _buildAnimatedSection(
                                        fade: _ctaFade,
                                        slide: _ctaSlide,
                                        child: Listener(
                                          onPointerDown: loginState.isLoading
                                              ? null
                                              : (_) => setState(
                                                  () => _isSubmitPressed = true,
                                                ),
                                          onPointerUp: (_) => setState(
                                            () => _isSubmitPressed = false,
                                          ),
                                          onPointerCancel: (_) => setState(
                                            () => _isSubmitPressed = false,
                                          ),
                                          child: AnimatedScale(
                                            scale: (_isSubmitPressed &&
                                                    !reduceMotion)
                                                ? 0.97
                                                : 1.0,
                                            duration: const Duration(
                                              milliseconds: 110,
                                            ),
                                            curve: Curves.easeOut,
                                            child: Stack(
                                              children: [
                                                FilledButton(
                                                  onPressed:
                                                      loginState.isLoading
                                                      ? null
                                                      : _submit,
                                                  style: FilledButton.styleFrom(
                                                    minimumSize:
                                                        const Size.fromHeight(
                                                          48,
                                                        ),
                                                  ),
                                                  child: AnimatedSwitcher(
                                                    duration: const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    child: loginState.isLoading
                                                        ? Row(
                                                            key:
                                                                const ValueKey(
                                                                  'loading',
                                                                ),
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              SizedBox(
                                                                height: 18,
                                                                width: 18,
                                                                child:
                                                                    CircularProgressIndicator(
                                                                      strokeWidth:
                                                                          2,
                                                                      color: scheme
                                                                          .onPrimary,
                                                                    ),
                                                              ),
                                                              const SizedBox(
                                                                width: 10,
                                                              ),
                                                              const Text(
                                                                'Memverifikasi...',
                                                              ),
                                                            ],
                                                          )
                                                        : const Row(
                                                            key: ValueKey(
                                                              'idle',
                                                            ),
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .login_rounded,
                                                                size: 18,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              Text('Masuk'),
                                                            ],
                                                          ),
                                                  ),
                                                ),
                                                if (!reduceMotion &&
                                                    !loginState.isLoading)
                                                  Positioned.fill(
                                                    child: IgnorePointer(
                                                      child: ClipRRect(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                        child: AnimatedBuilder(
                                                          animation:
                                                              _ambientController,
                                                          builder: (context, _) {
                                                            final p =
                                                                _shimmerProgress
                                                                    .value;
                                                            if (p < -0.5 ||
                                                                p > 1.5) {
                                                              return const SizedBox.shrink();
                                                            }
                                                            return FractionallySizedBox(
                                                              alignment:
                                                                  Alignment(
                                                                    p * 2 - 1,
                                                                    0,
                                                                  ),
                                                              widthFactor: 0.35,
                                                              child: DecoratedBox(
                                                                decoration: BoxDecoration(
                                                                  gradient:
                                                                      LinearGradient(
                                                                        colors: [
                                                                          scheme.onPrimary.withValues(
                                                                            alpha: 0.0,
                                                                          ),
                                                                          scheme.onPrimary.withValues(
                                                                            alpha: 0.16,
                                                                          ),
                                                                          scheme.onPrimary.withValues(
                                                                            alpha: 0.0,
                                                                          ),
                                                                        ],
                                                                      ),
                                                                ),
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                      ),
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
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildAnimatedSection(
                        fade: _ctaFade,
                        slide: _ctaSlide,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Belum memiliki akses? Hubungi Admin Akademiku.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            TextButton(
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
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('Daftar sebagai Dosen PA'),
                            ),
                          ],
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
