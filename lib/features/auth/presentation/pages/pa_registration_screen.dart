import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/validators/app_validators.dart';
import '../../domain/entities/pa_registration_result.dart';
import '../providers/auth_providers.dart';

/// Self-registration screen dedicated strictly to prospective Dosen PA accounts.
///
/// Accounts registered here never select a role from the client and remain
/// blocked (`PENDING` + email verification) until verified and approved by Admin.
class PaRegistrationScreen extends ConsumerStatefulWidget {
  const PaRegistrationScreen({super.key});

  @override
  ConsumerState<PaRegistrationScreen> createState() =>
      _PaRegistrationScreenState();
}

class _PaRegistrationScreenState extends ConsumerState<PaRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _identityNoteController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _agreedToPolicy = false;
  bool _showAgreementError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _identityNoteController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _showAgreementError = !_agreedToPolicy;
    });
    if (!formValid || !_agreedToPolicy) return;

    await ref.read(paRegistrationControllerProvider.notifier).register(
          fullName: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          identityNote: _identityNoteController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final regState = ref.watch(paRegistrationControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          ref.read(paRegistrationControllerProvider.notifier).clear();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Registrasi Dosen PA')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.spacingMd,
                vertical: AppConstants.spacingLg,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppConstants.maxFormWidth + 60,
                ),
                child: regState.result != null
                    ? _RegistrationSuccessView(result: regState.result!)
                    : Card(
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
                                  'Pendaftaran Akun Dosen Pembimbing Akademik',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Akun baru berstatus menunggu verifikasi email dan persetujuan Admin sebelum dapat mengakses data mahasiswa bimbingan.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (regState.errorMessage != null) ...[
                                  Container(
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
                                            regState.errorMessage!,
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
                                  const SizedBox(height: 16),
                                ],
                                TextFormField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  validator: AppValidators.fullName,
                                  onChanged: (_) => ref
                                      .read(
                                        paRegistrationControllerProvider
                                            .notifier,
                                      )
                                      .clearError(),
                                  decoration: const InputDecoration(
                                    labelText: 'Nama Lengkap & Gelar',
                                    hintText: 'Contoh: Dr. Budi Santoso, M.Kom.',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  validator: AppValidators.email,
                                  onChanged: (_) => ref
                                      .read(
                                        paRegistrationControllerProvider
                                            .notifier,
                                      )
                                      .clearError(),
                                  decoration: const InputDecoration(
                                    labelText: 'Email Kampus / Resmi',
                                    hintText: 'nama@kampus.ac.id',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _identityNoteController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Identitas Dosen / NIDN / Prodi (Opsional)',
                                    hintText:
                                        'Contoh: NIDN 0412088501 — Teknik Informatika',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  validator: AppValidators.registrationPassword,
                                  decoration: InputDecoration(
                                    labelText: 'Kata Sandi',
                                    helperText:
                                        'Minimal 8 karakter dengan kombinasi huruf dan angka.',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _confirmPasswordController,
                                  obscureText: _obscureConfirm,
                                  textInputAction: TextInputAction.done,
                                  validator: (val) =>
                                      AppValidators.confirmPassword(
                                        val,
                                        _passwordController.text,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: 'Konfirmasi Kata Sandi',
                                    prefixIcon: const Icon(
                                      Icons.lock_reset_outlined,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscureConfirm
                                          ? 'Tampilkan konfirmasi kata sandi'
                                          : 'Sembunyikan konfirmasi kata sandi',
                                      onPressed: () => setState(
                                        () => _obscureConfirm =
                                            !_obscureConfirm,
                                      ),
                                      icon: Icon(
                                        _obscureConfirm
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: _agreedToPolicy,
                                  onChanged: (checked) {
                                    setState(() {
                                      _agreedToPolicy = checked ?? false;
                                      if (_agreedToPolicy) {
                                        _showAgreementError = false;
                                      }
                                    });
                                  },
                                  title: Text(
                                    'Saya menyatakan identitas yang diisi benar dan menyetujui penggunaan data akademik sesuai kebijakan pendampingan PA.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                if (_showAgreementError) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      'Anda harus menyetujui pernyataan penggunaan aplikasi terlebih dahulu.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: scheme.error),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: regState.isSubmitting
                                      ? null
                                      : _submit,
                                  icon: regState.isSubmitting
                                      ? SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: scheme.onPrimary,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.app_registration_rounded,
                                        ),
                                  label: Text(
                                    regState.isSubmitting
                                        ? 'Mendaftarkan Akun...'
                                        : 'Ajukan Registrasi Dosen PA',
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
        ),
      ),
    );
  }
}

class _RegistrationSuccessView extends ConsumerWidget {
  const _RegistrationSuccessView({required this.result});

  final PaRegistrationResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusState = ref.watch(advisorStatusControllerProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              result.requiresEmailVerification
                  ? Icons.mark_email_unread_outlined
                  : Icons.hourglass_top_rounded,
              size: 48,
              color: colors.brandPrimary,
            ),
            const SizedBox(height: 14),
            Text(
              result.requiresEmailVerification
                  ? 'Verifikasi Email Diperlukan'
                  : 'Menunggu Persetujuan Admin',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              result.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.cardBorder),
              ),
              child: Text(
                'Langkah berikutnya:\n'
                '1. Buka kotak masuk (${result.email}) dan klik tautan verifikasi.\n'
                '2. Tunggu Admin meninjau dan menyetujui pengajuan Anda.\n'
                '3. Setelah disetujui, masuk kembali untuk melihat mahasiswa bimbingan Anda.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (statusState.feedbackMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                statusState.feedbackMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.brandSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (statusState.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                statusState.errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 18),
            if (result.requiresEmailVerification) ...[
              OutlinedButton.icon(
                onPressed: statusState.isBusy
                    ? null
                    : () => ref
                        .read(advisorStatusControllerProvider.notifier)
                        .resendVerificationEmail(result.email),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Kirim Ulang Email Verifikasi'),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton(
              onPressed: () {
                ref.read(paRegistrationControllerProvider.notifier).clear();
                Navigator.of(context).pop();
              },
              child: const Text('Kembali ke Halaman Masuk'),
            ),
          ],
        ),
      ),
    );
  }
}
