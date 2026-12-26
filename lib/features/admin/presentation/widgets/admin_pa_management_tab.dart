import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/advisight_filter_pill.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/admin_management_models.dart';
import '../providers/admin_providers.dart';
import 'admin_reset_password_dialog.dart';

enum _PaFilter { pending, approved, rejected, suspended, all }

/// Admin tab for reviewing PA registrations (approve, reject with reason,
/// suspend, reactivate) and inspecting active PA rosters.
class AdminPaManagementTab extends ConsumerStatefulWidget {
  const AdminPaManagementTab({super.key});

  @override
  ConsumerState<AdminPaManagementTab> createState() =>
      _AdminPaManagementTabState();
}

class _AdminPaManagementTabState extends ConsumerState<AdminPaManagementTab> {
  _PaFilter _filter = _PaFilter.pending;
  bool _isMutating = false;

  Future<void> _approve(AdminAdvisorAccount account) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Setujui Registrasi Dosen PA?'),
        content: Text(
          'Akun ${account.fullName} (${account.email}) akan diaktifkan sebagai Dosen PA dan dapat mengakses mahasiswa bimbingan yang ditugaskan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Setujui'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _runMutation(() async {
      await ref.read(adminManagementRepositoryProvider).approveAdvisor(
            actor: actor,
            advisorUserId: account.userId,
          );
    }, successMessage: 'Akun PA ${account.fullName} telah disetujui.');
  }

  Future<void> _reject(AdminAdvisorAccount account) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Tolak Registrasi Dosen PA',
        prompt: 'Berikan alasan penolakan untuk ${account.fullName}:',
        labelText: 'Alasan Penolakan',
        hintText: 'Contoh: Email bukan email institusi / NIDN belum sesuai.',
        confirmLabel: 'Tolak Pengajuan',
        requiredError: 'Alasan penolakan wajib diisi',
      ),
    );
    if (reason == null) return;

    await _runMutation(() async {
      await ref.read(adminManagementRepositoryProvider).rejectAdvisor(
            actor: actor,
            advisorUserId: account.userId,
            reason: reason,
          );
    }, successMessage: 'Registrasi ${account.fullName} ditolak.');
  }

  Future<void> _toggleSuspension(
    AdminAdvisorAccount account,
    AdvisorApprovalStatus targetStatus,
  ) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final isSuspending = targetStatus == AdvisorApprovalStatus.suspended;
    final String? noteResult;
    if (isSuspending) {
      noteResult = await showDialog<String>(
        context: context,
        builder: (_) => _TextPromptDialog(
          title: 'Nonaktifkan Akun PA?',
          prompt:
              'Akun ${account.fullName} tidak akan dapat melihat data mahasiswa selama dinonaktifkan.',
          labelText: 'Catatan Penonaktifan (Opsional)',
          confirmLabel: 'Nonaktifkan',
        ),
      );
      if (noteResult == null) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Aktifkan Kembali Akun PA?'),
          content: Text(
            'Akun ${account.fullName} akan diaktifkan kembali sebagai Dosen PA.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Aktifkan'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      noteResult = null;
    }

    await _runMutation(
      () async {
        await ref.read(adminManagementRepositoryProvider).setAdvisorStatus(
              actor: actor,
              advisorUserId: account.userId,
              status: targetStatus,
              reason: (noteResult != null && noteResult.trim().isNotEmpty)
                  ? noteResult.trim()
                  : null,
            );
      },
      successMessage: isSuspending
          ? 'Akun PA ${account.fullName} dinonaktifkan.'
          : 'Akun PA ${account.fullName} diaktifkan kembali.',
    );
  }

  Future<void> _deleteAdvisor(AdminAdvisorAccount account) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final adminPassword = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteAdvisorConfirmDialog(account: account),
    );
    if (adminPassword == null || adminPassword.isEmpty) return;

    await _runMutation(() async {
      await ref.read(adminManagementRepositoryProvider).deleteAdvisor(
            actor: actor,
            advisorUserId: account.userId,
            adminPassword: adminPassword,
          );
      ref.invalidate(adminAssignmentCandidatesProvider);
      ref.invalidate(adminAssignmentHistoryProvider);
    },
        successMessage:
            'Akun PA ${account.fullName} dan seluruh penugasannya telah dihapus.');
  }

  Future<void> _resetAdvisorPassword(AdminAdvisorAccount account) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final newPassword = await showAdminResetPasswordDialog(
      context,
      roleLabel: 'Dosen PA',
      fullName: account.fullName,
      identityLabel: account.email,
    );
    if (newPassword == null || newPassword.isEmpty) return;

    await _runMutation(() async {
      await ref
          .read(adminManagementRepositoryProvider)
          .resetManagedUserPassword(
            actor: actor,
            targetUserId: account.userId,
            newPassword: newPassword,
          );
    }, successMessage: 'Kata sandi PA ${account.fullName} berhasil diperbarui.');
  }

  Future<void> _runMutation(
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    setState(() => _isMutating = true);
    try {
      await action();
      ref.invalidate(adminAdvisorsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (e) {
      if (mounted) {
        final message = e is Failure ? e.message : e.toString();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) {
        setState(() => _isMutating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final advisorsAsync = ref.watch(adminAdvisorsListProvider);
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              for (final f in _PaFilter.values) ...[
                AdvisightFilterPill(
                  label: _filterLabel(f),
                  selected: _filter == f,
                  onTap: () => setState(() => _filter = f),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        Expanded(
          child: advisorsAsync.when(
            loading: () => const LoadingStateView(
              message: 'Memuat daftar pengajuan & akun Dosen PA...',
            ),
            error: (err, _) => ErrorStateView(
              title: 'Daftar Akun PA Belum Tersedia',
              message: err is Failure ? err.message : err.toString(),
              onRetry: () => ref.invalidate(adminAdvisorsListProvider),
            ),
            data: (accounts) {
              final filtered = accounts.where((a) {
                switch (_filter) {
                  case _PaFilter.pending:
                    return a.approvalStatus == AdvisorApprovalStatus.pending;
                  case _PaFilter.approved:
                    return a.approvalStatus == AdvisorApprovalStatus.approved;
                  case _PaFilter.rejected:
                    return a.approvalStatus == AdvisorApprovalStatus.rejected;
                  case _PaFilter.suspended:
                    return a.approvalStatus == AdvisorApprovalStatus.suspended;
                  case _PaFilter.all:
                    return true;
                }
              }).toList(growable: false);

              if (filtered.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(adminAdvisorsListProvider),
                  child: ListView(
                    children: [
                      const SizedBox(height: 60),
                      EmptyStateView(
                        icon: Icons.supervisor_account_outlined,
                        title: 'Tidak Ada Data PA',
                        subtitle:
                            'Belum ada akun Dosen PA dengan status ${_filterLabel(_filter)}.',
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(adminAdvisorsListProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final statusColor = _statusColor(
                      context,
                      item.approvalStatus,
                    );
                    final initials = item.fullName
                        .trim()
                        .split(RegExp(r'\s+'))
                        .where((part) => part.isNotEmpty)
                        .take(2)
                        .map((part) => part[0].toUpperCase())
                        .join();

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: statusColor.withValues(
                                    alpha: 0.14,
                                  ),
                                  foregroundColor: statusColor,
                                  child: Text(
                                    initials.isEmpty ? 'PA' : initials,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.fullName,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.email,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.onSurfaceVariant,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          StatusBadge(
                                            label: item.approvalStatus.dbValue,
                                            color: statusColor,
                                            backgroundColor:
                                                colors.surfaceSubtle,
                                            borderColor: colors.cardBorder,
                                          ),
                                          if (item.approvalStatus ==
                                              AdvisorApprovalStatus.approved)
                                            StatusBadge(
                                              label:
                                                  '${item.activeStudentCount} Bimbingan Aktif',
                                              color: colors.brandSecondary,
                                              backgroundColor:
                                                  colors.surfaceSubtle,
                                              borderColor: colors.cardBorder,
                                            ),
                                          if (item.identityNote != null &&
                                              item.identityNote!
                                                  .trim()
                                                  .isNotEmpty)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.badge_outlined,
                                                  size: 14,
                                                  color: theme.colorScheme.onSurfaceVariant,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'NIDN: ${item.identityNote}',
                                                  style: theme
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: theme.colorScheme.onSurfaceVariant,
                                                      ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Opsi Akun PA',
                                  enabled: !_isMutating,
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  onSelected: (value) {
                                    switch (value) {
                                      case 'password':
                                        _resetAdvisorPassword(item);
                                      case 'suspend':
                                        _toggleSuspension(
                                          item,
                                          AdvisorApprovalStatus.suspended,
                                        );
                                      case 'reactivate':
                                        _toggleSuspension(
                                          item,
                                          AdvisorApprovalStatus.approved,
                                        );
                                      case 'delete':
                                        _deleteAdvisor(item);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem<String>(
                                      value: 'password',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.lock_reset_rounded,
                                            size: 18,
                                          ),
                                          SizedBox(width: 10),
                                          Text('Ubah Password'),
                                        ],
                                      ),
                                    ),
                                    if (item.approvalStatus ==
                                        AdvisorApprovalStatus.approved)
                                      const PopupMenuItem<String>(
                                        value: 'suspend',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons
                                                  .pause_circle_outline_rounded,
                                              size: 18,
                                            ),
                                            SizedBox(width: 10),
                                            Text('Nonaktifkan'),
                                          ],
                                        ),
                                      ),
                                    if (item.approvalStatus ==
                                        AdvisorApprovalStatus.suspended)
                                      const PopupMenuItem<String>(
                                        value: 'reactivate',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.play_circle_outline_rounded,
                                              size: 18,
                                            ),
                                            SizedBox(width: 10),
                                            Text('Aktifkan Kembali'),
                                          ],
                                        ),
                                      ),
                                    const PopupMenuDivider(),
                                    PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_forever_outlined,
                                            size: 18,
                                            color: theme.colorScheme.error,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Hapus PA',
                                            style: TextStyle(
                                              color: theme.colorScheme.error,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (item.rejectionReason != null &&
                                item.rejectionReason!.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.error.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Catatan: ${item.rejectionReason}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              ),
                            ],
                            if (item.approvalStatus ==
                                    AdvisorApprovalStatus.pending ||
                                item.approvalStatus ==
                                    AdvisorApprovalStatus.rejected ||
                                item.approvalStatus ==
                                    AdvisorApprovalStatus.suspended) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (item.approvalStatus ==
                                        AdvisorApprovalStatus.pending)
                                      OutlinedButton.icon(
                                        onPressed: _isMutating
                                            ? null
                                            : () => _reject(item),
                                        icon: const Icon(
                                          Icons.cancel_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Tolak'),
                                      ),
                                    if (item.approvalStatus ==
                                            AdvisorApprovalStatus.pending ||
                                        item.approvalStatus ==
                                            AdvisorApprovalStatus.rejected)
                                      FilledButton.icon(
                                        onPressed: _isMutating
                                            ? null
                                            : () => _approve(item),
                                        icon: const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Setujui'),
                                      ),
                                    if (item.approvalStatus ==
                                        AdvisorApprovalStatus.suspended)
                                      FilledButton.tonalIcon(
                                        onPressed: _isMutating
                                            ? null
                                            : () => _toggleSuspension(
                                                item,
                                                AdvisorApprovalStatus.approved,
                                              ),
                                        icon: const Icon(
                                          Icons.play_circle_outline_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('Aktifkan Kembali'),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _filterLabel(_PaFilter filter) {
    switch (filter) {
      case _PaFilter.pending:
        return 'Menunggu';
      case _PaFilter.approved:
        return 'PA Aktif';
      case _PaFilter.rejected:
        return 'Ditolak';
      case _PaFilter.suspended:
        return 'Dinonaktifkan';
      case _PaFilter.all:
        return 'Semua';
    }
  }

  Color _statusColor(BuildContext context, AdvisorApprovalStatus status) {
    final colors = context.advisightColors;
    switch (status) {
      case AdvisorApprovalStatus.approved:
        return colors.brandPrimary;
      case AdvisorApprovalStatus.pending:
        return colors.brandSecondary;
      case AdvisorApprovalStatus.rejected:
      case AdvisorApprovalStatus.suspended:
      case AdvisorApprovalStatus.unknown:
        return Theme.of(context).colorScheme.error;
    }
  }
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.prompt,
    required this.labelText,
    required this.confirmLabel,
    this.hintText,
    this.requiredError,
  });

  final String title;
  final String prompt;
  final String labelText;
  final String confirmLabel;
  final String? hintText;
  final String? requiredError;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.prompt),
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller,
              maxLines: 3,
              validator: widget.requiredError == null
                  ? null
                  : (v) => (v == null || v.trim().isEmpty)
                      ? widget.requiredError
                      : null,
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _DeleteAdvisorConfirmDialog extends StatefulWidget {
  const _DeleteAdvisorConfirmDialog({required this.account});

  final AdminAdvisorAccount account;

  @override
  State<_DeleteAdvisorConfirmDialog> createState() =>
      _DeleteAdvisorConfirmDialogState();
}

class _DeleteAdvisorConfirmDialogState
    extends State<_DeleteAdvisorConfirmDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_passwordCtrl.text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final acc = widget.account;

    return AlertDialog(
      title: Text(
        'Hapus Akun Dosen PA Permanen?',
        style: TextStyle(color: scheme.error),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Akun ${acc.fullName} (${acc.email}) akan dihapus permanen. Seluruh penugasan mahasiswa bimbingan dari PA ini juga akan ikut terhapus.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Kata Sandi Admin',
                  hintText: 'Masukkan kata sandi akun Admin Anda',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscure
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (val) => (val == null || val.trim().isEmpty)
                    ? 'Kata sandi Admin wajib diisi'
                    : null,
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
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          child: const Text('Hapus Permanen'),
        ),
      ],
    );
  }
}
