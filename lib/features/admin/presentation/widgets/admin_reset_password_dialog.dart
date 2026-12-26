import 'package:flutter/material.dart';

import '../../../../core/validators/app_validators.dart';

/// Prompts Admin to enter and confirm a new password for a Dosen PA or Student.
Future<String?> showAdminResetPasswordDialog(
  BuildContext context, {
  required String roleLabel,
  required String fullName,
  required String identityLabel,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _AdminResetPasswordDialog(
      roleLabel: roleLabel,
      fullName: fullName,
      identityLabel: identityLabel,
    ),
  );
}

class _AdminResetPasswordDialog extends StatefulWidget {
  const _AdminResetPasswordDialog({
    required this.roleLabel,
    required this.fullName,
    required this.identityLabel,
  });

  final String roleLabel;
  final String fullName;
  final String identityLabel;

  @override
  State<_AdminResetPasswordDialog> createState() =>
      _AdminResetPasswordDialogState();
}

class _AdminResetPasswordDialogState extends State<_AdminResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_passwordCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text('Ubah Password ${widget.roleLabel}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.fullName} (${widget.identityLabel})',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscureNew,
                autofocus: true,
                textInputAction: TextInputAction.next,
                validator: AppValidators.registrationPassword,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Baru',
                  helperText:
                      'Minimal 8 karakter dengan kombinasi huruf dan angka.',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscureNew
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    onPressed: () => setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                validator: (val) =>
                    AppValidators.confirmPassword(val, _passwordCtrl.text),
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi Baru',
                  prefixIcon: const Icon(Icons.lock_reset_outlined),
                  suffixIcon: IconButton(
                    tooltip: _obscureConfirm
                        ? 'Tampilkan konfirmasi'
                        : 'Sembunyikan konfirmasi',
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan Password'),
        ),
      ],
    );
  }
}
