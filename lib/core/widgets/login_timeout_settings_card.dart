import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/login_timeout_provider.dart';
import '../theme/advisight_colors.dart';
import 'advisight_filter_pill.dart';
import 'status_badge.dart';

/// Card allowing Admin, Dosen PA, and Mahasiswa to enable/disable automatic
/// logout after the app is closed/backgrounded and configure its timeout.
class LoginTimeoutSettingsCard extends ConsumerWidget {
  const LoginTimeoutSettingsCard({super.key});

  static const List<int> _presets = [15, 30, 60, 120];

  Future<void> _openCustomDialog(
    BuildContext context,
    WidgetRef ref,
    int currentMinutes,
  ) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _CustomTimeoutDialog(initialMinutes: currentMinutes),
    );
    if (result != null) {
      await ref.read(loginTimeoutProvider.notifier).setTimeoutMinutes(result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(loginTimeoutProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;
    final formatted = formatTimeoutDurationLabel(settings.timeoutMinutes);
    final isPreset = _presets.contains(settings.timeoutMinutes);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.timer_outlined),
            title: const Text('Batas Waktu Sesi Otomatis'),
            subtitle: Text(
              settings.enabled
                  ? 'Logout otomatis jika aplikasi ditutup lebih dari $formatted'
                  : 'Nonaktif — akun tetap masuk saat aplikasi ditutup',
            ),
            value: settings.enabled,
            onChanged: (val) =>
                ref.read(loginTimeoutProvider.notifier).setEnabled(val),
          ),
          if (settings.enabled) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Durasi Timeout',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusBadge(
                        label: formatted,
                        color: colors.brandPrimary,
                        backgroundColor: colors.surfaceSubtle,
                        borderColor: colors.cardBorder,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mins in _presets)
                        AdvisightFilterPill(
                          label: formatTimeoutDurationLabel(mins),
                          selected: settings.timeoutMinutes == mins,
                          onTap: () => ref
                              .read(loginTimeoutProvider.notifier)
                              .setTimeoutMinutes(mins),
                        ),
                      AdvisightFilterPill(
                        label: isPreset ? 'Atur Waktu' : 'Atur ($formatted)',
                        selected: !isPreset,
                        showCheckmark: false,
                        icon: Icons.edit_outlined,
                        onTap: () => _openCustomDialog(
                          context,
                          ref,
                          settings.timeoutMinutes,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Timer berjalan otomatis saat aplikasi ditutup atau dipindahkan ke latar belakang.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomTimeoutDialog extends StatefulWidget {
  const _CustomTimeoutDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_CustomTimeoutDialog> createState() => _CustomTimeoutDialogState();
}

class _CustomTimeoutDialogState extends State<_CustomTimeoutDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.initialMinutes}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsed = int.parse(_controller.text.trim());
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Atur Waktu Login Timeout'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Durasi (menit)',
            hintText: 'Contoh: 30',
            helperText:
                'Masukkan $minLoginTimeoutMinutes–$maxLoginTimeoutMinutes menit (1 hari maks).',
            suffixText: 'menit',
          ),
          validator: (val) {
            final parsed = int.tryParse(val?.trim() ?? '');
            if (parsed == null) {
              return 'Masukkan angka durasi dalam menit';
            }
            if (parsed < minLoginTimeoutMinutes ||
                parsed > maxLoginTimeoutMinutes) {
              return 'Durasi harus antara $minLoginTimeoutMinutes–$maxLoginTimeoutMinutes menit';
            }
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
