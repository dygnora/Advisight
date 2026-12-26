import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/theme/student_status_colors.dart';
import '../../../../features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/admin_management_models.dart';
import '../providers/admin_providers.dart';
import 'admin_reset_password_dialog.dart';

/// Admin tab for NIM-based single & bulk activation of Student accounts
/// strictly from existing AkademikQ respondents, without email invites/SMTP.
class AdminStudentAccountTab extends ConsumerStatefulWidget {
  const AdminStudentAccountTab({super.key});

  @override
  ConsumerState<AdminStudentAccountTab> createState() =>
      _AdminStudentAccountTabState();
}

class _AdminStudentAccountTabState
    extends ConsumerState<AdminStudentAccountTab> {
  final _searchCtrl = TextEditingController();
  final Set<String> _selectedIds = <String>{};
  bool _showLinked = false;
  bool _isProvisioning = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _activateRespondents(
    List<UnlinkedRespondentCandidate> targets,
  ) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isProvisioning || targets.isEmpty) {
      return;
    }

    final isBulk = targets.length > 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isBulk
              ? 'Aktivasi Massal Akun Mahasiswa (${targets.length})?'
              : 'Aktivasi Akun Mahasiswa (NIM)?',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isBulk) ...[
                Text('Nama: ${targets.first.fullName}'),
                Text('NIM: ${targets.first.nim}'),
                Text('Prodi: ${targets.first.studyProgramName}'),
                Text(
                  'Konsentrasi: ${targets.first.concentrationName} (${targets.first.classType.dbValue} ${targets.first.cohortYear})',
                ),
              ] else ...[
                Text(
                  'Sebanyak ${targets.length} responden terpilih dari AkademikQ akan diaktifkan akunnya:',
                ),
                const SizedBox(height: 8),
                for (final r in targets.take(5))
                  Text('• ${r.fullName} (${r.nim})'),
                if (targets.length > 5)
                  Text('... dan ${targets.length - 5} mahasiswa lainnya.'),
              ],
              const SizedBox(height: 12),
              Text(
                'Username login dan kata sandi awal menggunakan NIM mahasiswa. Saat pertama kali masuk, mahasiswa direkomendasikan segera mengganti kata sandi.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.verified_user_outlined, size: 18),
            label: Text(isBulk ? 'Aktivasi (${targets.length})' : 'Aktivasi Akun'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProvisioning = true);
    try {
      final repo = ref.read(adminManagementRepositoryProvider);
      final StudentProvisioningResult result;
      if (targets.length == 1) {
        result = await repo.provisionStudentAccount(
          actor: actor,
          request: StudentProvisioningRequest(
            respondentId: targets.first.respondentId,
          ),
        );
      } else {
        result = await repo.activateStudentAccountsBulk(
          actor: actor,
          respondentIds:
              targets.map((e) => e.respondentId).toList(growable: false),
        );
      }

      _selectedIds.removeAll(targets.map((e) => e.respondentId));
      ref.invalidate(adminUnlinkedRespondentsProvider);
      ref.invalidate(adminLinkedStudentsProvider);
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (ctx) => _ActivationSummaryDialog(result: result),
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

  Future<void> _resetStudentPassword(LinkedStudentAccount student) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isProvisioning) return;

    final newPassword = await showAdminResetPasswordDialog(
      context,
      roleLabel: 'Mahasiswa',
      fullName: student.fullName,
      identityLabel: 'NIM ${student.loginNim}',
    );
    if (newPassword == null || newPassword.isEmpty) return;

    setState(() => _isProvisioning = true);
    try {
      await ref
          .read(adminManagementRepositoryProvider)
          .resetManagedUserPassword(
            actor: actor,
            targetUserId: student.userId,
            newPassword: newPassword,
          );
      ref.invalidate(adminLinkedStudentsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Kata sandi Mahasiswa ${student.fullName} berhasil diperbarui.',
            ),
          ),
        );
      }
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
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  segments: const [
                    ButtonSegment<bool>(
                      value: false,
                      icon: Icon(Icons.person_add_alt_outlined, size: 18),
                      label: Text(
                        'Belum Aktif',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      icon: Icon(Icons.verified_user_outlined, size: 18),
                      label: Text(
                        'Sudah Aktif',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: {_showLinked},
                  onSelectionChanged: (sel) =>
                      setState(() => _showLinked = sel.first),
                ),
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
        message: 'Memuat responden AkademikQ yang belum aktif...',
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
          return LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: const EmptyStateView(
                  icon: Icons.person_search_outlined,
                  title: 'Tidak Ada Responden Tersedia',
                  subtitle:
                      'Semua responden AkademikQ sudah diaktifkan atau tidak sesuai pencarian.',
                ),
              ),
            ),
          );
        }

        final selectedCandidates = filtered
            .where((r) => _selectedIds.contains(r.respondentId))
            .toList(growable: false);
        final allSelected =
            filtered.isNotEmpty && selectedCandidates.length == filtered.length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${filtered.length} responden siap aktivasi',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isProvisioning
                        ? null
                        : () {
                            setState(() {
                              if (allSelected) {
                                _selectedIds.removeAll(
                                  filtered.map((e) => e.respondentId),
                                );
                              } else {
                                _selectedIds.addAll(
                                  filtered.map((e) => e.respondentId),
                                );
                              }
                            });
                          },
                    icon: Icon(
                      allSelected
                          ? Icons.deselect_outlined
                          : Icons.select_all_rounded,
                      size: 18,
                    ),
                    label: Text(
                      allSelected
                          ? 'Batal Pilih Semua'
                          : 'Pilih Semua (${filtered.length})',
                    ),
                  ),
                ],
              ),
            ),
            if (selectedCandidates.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.brandPrimary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: colors.brandPrimary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: _isProvisioning
                          ? null
                          : () => setState(() {
                              _selectedIds.removeAll(
                                filtered.map((e) => e.respondentId),
                              );
                            }),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Batal'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _isProvisioning
                          ? null
                          : () => _activateRespondents(selectedCandidates),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: Text(
                        'Aktivasi Terpilih (${selectedCandidates.length})',
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(adminUnlinkedRespondentsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = filtered[index];
                    final checked = _selectedIds.contains(r.respondentId);
                    void toggleSelected() {
                      if (_isProvisioning) return;
                      setState(() {
                        if (checked) {
                          _selectedIds.remove(r.respondentId);
                        } else {
                          _selectedIds.add(r.respondentId);
                        }
                      });
                    }

                    return Card(
                      color: checked
                          ? colors.brandPrimary.withValues(alpha: 0.05)
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: checked
                              ? colors.brandPrimary.withValues(alpha: 0.45)
                              : colors.cardBorder,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: toggleSelected,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                value: checked,
                                onChanged: _isProvisioning
                                    ? null
                                    : (_) => toggleSelected(),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.fullName,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        StatusBadge(
                                          label: 'NIM ${r.nim}',
                                          color: colors.brandPrimary,
                                          backgroundColor: colors.surfaceSubtle,
                                          borderColor: colors.cardBorder,
                                        ),
                                        Text(
                                          '${r.classType.dbValue} ${r.cohortYear}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme.colorScheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${r.concentrationName} • ${r.studyProgramName}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme.colorScheme.onSurfaceVariant,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: _isProvisioning
                                    ? null
                                    : () => _activateRespondents([r]),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                                child: const Text('Aktivasi'),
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
          ],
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
    final brightness = theme.brightness;
    final warnColors = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.medium,
      brightness: brightness,
    );
    final okColors = StudentStatusColorMapper.fromPriority(
      category: PriorityCategory.low,
      brightness: brightness,
    );

    return linkedAsync.when(
      loading: () => const LoadingStateView(
        message: 'Memuat daftar akun mahasiswa aktif...',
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
              s.loginNim.toLowerCase().contains(query);
        }).toList(growable: false);

        if (filtered.isEmpty) {
          return LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: const EmptyStateView(
                  icon: Icons.link_outlined,
                  title: 'Belum Ada Akun Mahasiswa Aktif',
                  subtitle:
                      'Aktivasi akun mahasiswa dari daftar responden AkademikQ.',
                ),
              ),
            ),
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${filtered.length} akun mahasiswa terdaftar',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(adminLinkedStudentsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final s = filtered[index];
                    final needsPwdChange = s.initialPasswordChangeRecommended;
                    final initials = s.fullName
                        .trim()
                        .split(RegExp(r'\s+'))
                        .where((part) => part.isNotEmpty)
                        .take(2)
                        .map((part) => part[0].toUpperCase())
                        .join();

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 19,
                                  backgroundColor:
                                      (s.isActive
                                              ? colors.brandPrimary
                                              : theme.colorScheme.error)
                                          .withValues(alpha: 0.12),
                                  foregroundColor: s.isActive
                                      ? colors.brandPrimary
                                      : theme.colorScheme.error,
                                  child: Text(
                                    initials.isEmpty ? 'M' : initials,
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: s.isActive
                                              ? colors.brandPrimary
                                              : theme.colorScheme.error,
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
                                        s.fullName,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'NIM ${s.loginNim} • ${s.concentrationName} (${s.classType.dbValue} ${s.cohortYear})',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.onSurfaceVariant,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge(
                                  label: s.isActive ? 'Aktif (NIM)' : 'Nonaktif',
                                  color: s.isActive
                                      ? colors.brandPrimary
                                      : theme.colorScheme.error,
                                  backgroundColor: colors.surfaceSubtle,
                                  borderColor: colors.cardBorder,
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Divider(
                                height: 1,
                                color: colors.cardBorder,
                              ),
                            ),
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusBadge(
                                    label: needsPwdChange
                                        ? 'Password Awal Belum Diubah'
                                        : 'Password Pribadi Aktif',
                                    color: needsPwdChange
                                        ? warnColors.foregroundColor
                                        : okColors.foregroundColor,
                                    backgroundColor: needsPwdChange
                                        ? warnColors.softBackground
                                        : okColors.softBackground,
                                    borderColor: needsPwdChange
                                        ? warnColors.borderColor
                                        : okColors.borderColor,
                                    icon: needsPwdChange
                                        ? Icons.warning_amber_rounded
                                        : Icons.lock_outline_rounded,
                                  ),
                                  TextButton.icon(
                                    onPressed: _isProvisioning
                                        ? null
                                        : () => _resetStudentPassword(s),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.lock_reset_rounded,
                                      size: 17,
                                    ),
                                    label: const Text('Ubah Password'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ActivationSummaryDialog extends StatelessWidget {
  const _ActivationSummaryDialog({required this.result});

  final StudentProvisioningResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Hasil Aktivasi Akun Mahasiswa'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.message),
            const SizedBox(height: 10),
            Text(
              'Diaktifkan: ${result.activatedCount} • Sudah Aktif: ${result.alreadyLinkedCount} • Gagal: ${result.failedCount}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (result.items.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final item in result.items.take(15))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${item.fullName ?? item.respondentId} (${item.nim ?? "-"}): ${item.status} — ${item.message}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (result.items.length > 15)
                Text(
                  '... dan ${result.items.length - 15} hasil lainnya.',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}
