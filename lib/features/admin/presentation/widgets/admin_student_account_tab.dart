import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/validators/app_validators.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/admin_management_models.dart';
import '../providers/admin_providers.dart';

/// Admin tab for provisioning 1:1 Student accounts from existing AkademikQ
/// respondents via invite/password-setup link without Admin setting or seeing
/// student personal passwords.
class AdminStudentAccountTab extends ConsumerStatefulWidget {
  const AdminStudentAccountTab({super.key});

  @override
  ConsumerState<AdminStudentAccountTab> createState() =>
      _AdminStudentAccountTabState();
}

class _AdminStudentAccountTabState
    extends ConsumerState<AdminStudentAccountTab> {
  final _searchCtrl = TextEditingController();
  bool _showLinked = false;
  bool _isProvisioning = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openProvisionDialog(
    UnlinkedRespondentCandidate candidate,
  ) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isProvisioning) return;

    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ProvisionEmailDialog(candidate: candidate),
    );
    if (email == null || email.isEmpty) return;

    setState(() => _isProvisioning = true);
    try {
      final result = await ref
          .read(adminManagementRepositoryProvider)
          .provisionStudentAccount(
            actor: actor,
            request: StudentProvisioningRequest(
              respondentId: candidate.respondentId,
              email: email,
            ),
          );
      ref.invalidate(adminUnlinkedRespondentsProvider);
      ref.invalidate(adminLinkedStudentsProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Akun Mahasiswa Disiapkan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(result.message),
              const SizedBox(height: 8),
              Text('Email: ${result.email}'),
              if (result.oneTimeSetupLink != null &&
                  result.oneTimeSetupLink!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Tautan Pengaturan Kata Sandi (sekali pakai):',
                  style: Theme.of(ctx).textTheme.labelMedium,
                ),
                const SizedBox(height: 4),
                SelectableText(
                  result.oneTimeSetupLink!,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        final msg = e is Failure ? e.message : e.toString();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) {
        setState(() => _isProvisioning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(
                    value: false,
                    icon: Icon(Icons.person_add_alt_outlined),
                    label: Text('Belum Punya Akun'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    icon: Icon(Icons.link_rounded),
                    label: Text('Sudah Terhubung'),
                  ),
                ],
                selected: {_showLinked},
                onSelectionChanged: (sel) =>
                    setState(() => _showLinked = sel.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau NIM mahasiswa...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () => setState(() => _searchCtrl.clear()),
                          icon: const Icon(Icons.clear_rounded),
                        ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _showLinked
              ? _buildLinkedList(context, query, theme, colors)
              : _buildUnlinkedList(context, query, theme, colors),
        ),
      ],
    );
  }

  Widget _buildUnlinkedList(
    BuildContext context,
    String query,
    ThemeData theme,
    AdvisightColors colors,
  ) {
    final unlinkedAsync = ref.watch(adminUnlinkedRespondentsProvider);
    return unlinkedAsync.when(
      loading: () => const LoadingStateView(
        message: 'Memuat responden AkademikQ yang belum memiliki akun...',
      ),
      error: (err, _) => ErrorStateView(
        title: 'Daftar Responden Belum Tersedia',
        message: err is Failure ? err.message : err.toString(),
        onRetry: () => ref.invalidate(adminUnlinkedRespondentsProvider),
      ),
      data: (items) {
        final filtered = items.where((r) {
          if (query.isEmpty) return true;
          return r.fullName.toLowerCase().contains(query) ||
              r.nim.toLowerCase().contains(query);
        }).toList(growable: false);

        if (filtered.isEmpty) {
          return const EmptyStateView(
            icon: Icons.person_search_outlined,
            title: 'Tidak Ada Responden Tersedia',
            subtitle:
                'Semua responden AkademikQ sudah memiliki akun atau tidak sesuai kata kunci pencarian.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(adminUnlinkedRespondentsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final r = filtered[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    r.fullName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'NIM ${r.nim} • ${r.concentrationName}\n'
                    '${r.studyProgramName} (${r.classType.dbValue} ${r.cohortYear})',
                  ),
                  isThreeLine: true,
                  trailing: FilledButton.tonal(
                    onPressed:
                        _isProvisioning ? null : () => _openProvisionDialog(r),
                    child: const Text('Buat Akun'),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLinkedList(
    BuildContext context,
    String query,
    ThemeData theme,
    AdvisightColors colors,
  ) {
    final linkedAsync = ref.watch(adminLinkedStudentsProvider);
    return linkedAsync.when(
      loading: () => const LoadingStateView(
        message: 'Memuat daftar akun mahasiswa terhubung...',
      ),
      error: (err, _) => ErrorStateView(
        title: 'Daftar Akun Mahasiswa Belum Tersedia',
        message: err is Failure ? err.message : err.toString(),
        onRetry: () => ref.invalidate(adminLinkedStudentsProvider),
      ),
      data: (items) {
        final filtered = items.where((s) {
          if (query.isEmpty) return true;
          return s.fullName.toLowerCase().contains(query) ||
              s.nim.toLowerCase().contains(query) ||
              s.email.toLowerCase().contains(query);
        }).toList(growable: false);

        if (filtered.isEmpty) {
          return const EmptyStateView(
            icon: Icons.link_outlined,
            title: 'Belum Ada Akun Mahasiswa Terhubung',
            subtitle: 'Buat akun mahasiswa dari daftar responden AkademikQ.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminLinkedStudentsProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final s = filtered[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    s.fullName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'NIM ${s.nim} • ${s.email}\n'
                    '${s.concentrationName} (${s.classType.dbValue} ${s.cohortYear})',
                  ),
                  isThreeLine: true,
                  trailing: StatusBadge(
                    label: s.isActive ? 'Aktif (1:1)' : 'Nonaktif',
                    color: s.isActive
                        ? colors.brandPrimary
                        : theme.colorScheme.error,
                    backgroundColor: colors.surfaceSubtle,
                    borderColor: colors.cardBorder,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProvisionEmailDialog extends StatefulWidget {
  const _ProvisionEmailDialog({required this.candidate});

  final UnlinkedRespondentCandidate candidate;

  @override
  State<_ProvisionEmailDialog> createState() => _ProvisionEmailDialogState();
}

class _ProvisionEmailDialogState extends State<_ProvisionEmailDialog> {
  final _emailCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final candidate = widget.candidate;
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Buat Akun Mahasiswa (1:1)'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Konfirmasi identitas responden AkademikQ:',
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              Text('Nama: ${candidate.fullName}'),
              Text('NIM: ${candidate.nim}'),
              Text('Prodi: ${candidate.studyProgramName}'),
              Text('Konsentrasi: ${candidate.concentrationName}'),
              Text(
                'Kelas / Angkatan: ${candidate.classType.dbValue} / ${candidate.cohortYear}',
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                validator: AppValidators.email,
                decoration: const InputDecoration(
                  labelText: 'Email Mahasiswa',
                  hintText: 'nim@global.ac.id',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Sistem mengirimkan undangan / tautan pengaturan kata sandi ke email mahasiswa. Admin tidak menentukan atau melihat kata sandi pribadi mahasiswa.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _emailCtrl.text.trim());
            }
          },
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Kirim Undangan Akun'),
        ),
      ],
    );
  }
}
