import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/theme/advisight_colors.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/loading_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/admin_management_models.dart';
import '../providers/admin_providers.dart';

enum _AssignmentStatusFilter { unassignedOnly, all, assignedOnly }

/// Admin tab for flexible per-student PA assignment supporting multi-class
/// advisors, multi-PA concentrations, explicit manual selection, safe
/// transfer, unassign, and full historical audit view.
class AdminPaAssignmentTab extends ConsumerStatefulWidget {
  const AdminPaAssignmentTab({super.key});

  @override
  ConsumerState<AdminPaAssignmentTab> createState() =>
      _AdminPaAssignmentTabState();
}

class _AdminPaAssignmentTabState extends ConsumerState<AdminPaAssignmentTab> {
  final _searchCtrl = TextEditingController();
  String? _selectedAdvisorId;
  String? _selectedProdiId;
  String? _selectedConcentrationId;
  ClassType? _selectedClassType;
  int? _selectedCohortYear;
  _AssignmentStatusFilter _statusFilter = _AssignmentStatusFilter.unassignedOnly;
  bool _showHistory = false;
  bool _isMutating = false;

  final Set<String> _checkedRespondentIds = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AdminAssignmentCandidate> _applyFilters(
    List<AdminAssignmentCandidate> all,
  ) {
    final query = _searchCtrl.text.trim().toLowerCase();
    return all.where((c) {
      if (_selectedProdiId != null && c.studyProgramId != _selectedProdiId) {
        return false;
      }
      if (_selectedConcentrationId != null &&
          c.concentrationId != _selectedConcentrationId) {
        return false;
      }
      if (_selectedClassType != null && c.classType != _selectedClassType) {
        return false;
      }
      if (_selectedCohortYear != null && c.cohortYear != _selectedCohortYear) {
        return false;
      }
      switch (_statusFilter) {
        case _AssignmentStatusFilter.unassignedOnly:
          if (c.hasActiveAdvisor) return false;
        case _AssignmentStatusFilter.assignedOnly:
          if (!c.hasActiveAdvisor) return false;
        case _AssignmentStatusFilter.all:
          break;
      }
      if (query.isNotEmpty) {
        final matchName = c.fullName.toLowerCase().contains(query);
        final matchNim = c.nim.toLowerCase().contains(query);
        if (!matchName && !matchNim) return false;
      }
      return true;
    }).toList(growable: false);
  }

  Future<void> _assignSelected({
    required AdminAdvisorAccount targetAdvisor,
    required List<AdminAssignmentCandidate> allCandidates,
  }) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;
    if (_checkedRespondentIds.isEmpty) return;

    final selectedCandidates = allCandidates
        .where((c) => _checkedRespondentIds.contains(c.respondentId))
        .toList(growable: false);
    final transferCount = selectedCandidates
        .where(
          (c) => c.hasActiveAdvisor && c.activeAdvisorId != targetAdvisor.userId,
        )
        .length;

    final note = await showDialog<String>(
      context: context,
      builder: (_) => _AssignmentConfirmDialog(
        targetAdvisorName: targetAdvisor.fullName,
        selectedCount: selectedCandidates.length,
        transferCount: transferCount,
      ),
    );
    if (note == null) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(adminManagementRepositoryProvider).assignStudentsToAdvisor(
            actor: actor,
            advisorId: targetAdvisor.userId,
            respondentIds: _checkedRespondentIds.toList(growable: false),
            transferExisting: transferCount > 0,
            note: note.isEmpty ? null : note,
          );
      _checkedRespondentIds.clear();
      ref.invalidate(adminAssignmentCandidatesProvider);
      ref.invalidate(adminAssignmentHistoryProvider);
      ref.invalidate(adminAdvisorsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Berhasil menugaskan ${selectedCandidates.length} mahasiswa ke ${targetAdvisor.fullName}.',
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
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _unassignStudent(AdminAssignmentCandidate candidate) async {
    final actor = ref.read(currentAdvisorProvider).asData?.value;
    if (actor == null || !actor.isAdmin || _isMutating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akhiri Penugasan Aktif?'),
        content: Text(
          'Penugasan ${candidate.fullName} (${candidate.nim}) dengan PA ${candidate.activeAdvisorName ?? "-"} akan dinonaktifkan. Riwayat tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Akhiri Penugasan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(adminManagementRepositoryProvider).unassignStudentAdvisor(
            actor: actor,
            respondentId: candidate.respondentId,
          );
      ref.invalidate(adminAssignmentCandidatesProvider);
      ref.invalidate(adminAssignmentHistoryProvider);
      ref.invalidate(adminAdvisorsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Penugasan aktif ${candidate.fullName} diakhiri.'),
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
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final advisorsAsync = ref.watch(adminAdvisorsListProvider);
    final candidatesAsync = ref.watch(adminAssignmentCandidatesProvider);
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.assignment_ind_outlined, size: 18),
                  label: Text(
                    'Atur Penugasan',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.history_rounded, size: 18),
                  label: Text(
                    'Riwayat Penugasan',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_showHistory},
              onSelectionChanged: (s) => setState(() => _showHistory = s.first),
            ),
          ),
        ),
        Expanded(
          child: _showHistory
              ? _buildHistoryView(context, theme, colors)
              : _buildAssignmentWorkspace(
                  context,
                  advisorsAsync,
                  candidatesAsync,
                  theme,
                  colors,
                ),
        ),
      ],
    );
  }

  Widget _buildAssignmentWorkspace(
    BuildContext context,
    AsyncValue<List<AdminAdvisorAccount>> advisorsAsync,
    AsyncValue<List<AdminAssignmentCandidate>> candidatesAsync,
    ThemeData theme,
    AdvisightColors colors,
  ) {
    return advisorsAsync.when(
      loading: () => const LoadingStateView(message: 'Memuat daftar PA aktif...'),
      error: (err, _) => ErrorStateView(
        title: 'Data Penugasan Belum Tersedia',
        message: err is Failure ? err.message : err.toString(),
        onRetry: () {
          ref.invalidate(adminAdvisorsListProvider);
          ref.invalidate(adminAssignmentCandidatesProvider);
        },
      ),
      data: (advisors) {
        final approvedAdvisors = advisors
            .where((a) => a.approvalStatus == AdvisorApprovalStatus.approved)
            .toList(growable: false);

        if (approvedAdvisors.isEmpty) {
          return const EmptyStateView(
            icon: Icons.school_outlined,
            title: 'Belum Ada Dosen PA Aktif',
            subtitle:
                'Setujui minimal satu registrasi Dosen PA terlebih dahulu sebelum mengatur penugasan mahasiswa.',
          );
        }

        final selectedAdvisor = approvedAdvisors.firstWhere(
          (a) => a.userId == _selectedAdvisorId,
          orElse: () => approvedAdvisors.first,
        );

        return candidatesAsync.when(
          loading: () =>
              const LoadingStateView(message: 'Memuat daftar mahasiswa...'),
          error: (err, _) => ErrorStateView(
            title: 'Daftar Mahasiswa Belum Tersedia',
            message: err is Failure ? err.message : err.toString(),
            onRetry: () => ref.invalidate(adminAssignmentCandidatesProvider),
          ),
          data: (allCandidates) {
            final filtered = _applyFilters(allCandidates);

            final prodiOptions = <String, String>{
              for (final c in allCandidates)
                if (c.studyProgramId.isNotEmpty)
                  c.studyProgramId: c.studyProgramName,
            };
            final concOptions = <String, String>{
              for (final c in allCandidates)
                if (c.concentrationId.isNotEmpty &&
                    (_selectedProdiId == null ||
                        c.studyProgramId == _selectedProdiId))
                  c.concentrationId: c.concentrationName,
            };
            final yearOptions =
                allCandidates
                    .map((c) => c.cohortYear)
                    .where((y) => y > 0)
                    .toSet()
                    .toList()
                  ..sort();

            return Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: selectedAdvisor.userId,
                                decoration: const InputDecoration(
                                  labelText: 'Pilih Dosen PA Aktif',
                                  prefixIcon: Icon(Icons.school_outlined),
                                ),
                                items: approvedAdvisors
                                    .map(
                                      (a) => DropdownMenuItem<String>(
                                        value: a.userId,
                                        child: Text(
                                          '${a.fullName} (${a.activeStudentCount} mahasiswa)',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                                onChanged: (v) =>
                                    setState(() => _selectedAdvisorId = v),
                              ),
                              const SizedBox(height: 10),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    DropdownButton<String?>(
                                      value: prodiOptions.containsKey(
                                            _selectedProdiId,
                                          )
                                          ? _selectedProdiId
                                          : null,
                                      hint: const Text('Semua Prodi'),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Semua Prodi'),
                                        ),
                                        ...prodiOptions.entries.map(
                                          (e) => DropdownMenuItem<String?>(
                                            value: e.key,
                                            child: Text(e.value),
                                          ),
                                        ),
                                      ],
                                      onChanged: (v) => setState(() {
                                        _selectedProdiId = v;
                                        _selectedConcentrationId = null;
                                      }),
                                    ),
                                    const SizedBox(width: 10),
                                    DropdownButton<String?>(
                                      value: concOptions.containsKey(
                                            _selectedConcentrationId,
                                          )
                                          ? _selectedConcentrationId
                                          : null,
                                      hint: const Text('Semua Konsentrasi'),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Semua Konsentrasi'),
                                        ),
                                        ...concOptions.entries.map(
                                          (e) => DropdownMenuItem<String?>(
                                            value: e.key,
                                            child: Text(e.value),
                                          ),
                                        ),
                                      ],
                                      onChanged: (v) => setState(
                                        () => _selectedConcentrationId = v,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    DropdownButton<ClassType?>(
                                      value: _selectedClassType,
                                      hint: const Text('Semua Kelas'),
                                      items: [
                                        const DropdownMenuItem<ClassType?>(
                                          value: null,
                                          child: Text('Semua Kelas'),
                                        ),
                                        ...ClassType.values.map(
                                          (t) => DropdownMenuItem<ClassType?>(
                                            value: t,
                                            child: Text(t.dbValue),
                                          ),
                                        ),
                                      ],
                                      onChanged: (v) => setState(
                                        () => _selectedClassType = v,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    DropdownButton<int?>(
                                      value: yearOptions.contains(
                                            _selectedCohortYear,
                                          )
                                          ? _selectedCohortYear
                                          : null,
                                      hint: const Text('Semua Angkatan'),
                                      items: [
                                        const DropdownMenuItem<int?>(
                                          value: null,
                                          child: Text('Semua Angkatan'),
                                        ),
                                        ...yearOptions.map(
                                          (y) => DropdownMenuItem<int?>(
                                            value: y,
                                            child: Text('$y'),
                                          ),
                                        ),
                                      ],
                                      onChanged: (v) => setState(
                                        () => _selectedCohortYear = v,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _searchCtrl,
                                      onChanged: (_) => setState(() {}),
                                      decoration: const InputDecoration(
                                        hintText: 'Filter nama / NIM...',
                                        prefixIcon: Icon(Icons.search_rounded),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  DropdownButton<_AssignmentStatusFilter>(
                                    value: _statusFilter,
                                    items: const [
                                      DropdownMenuItem(
                                        value:
                                            _AssignmentStatusFilter.unassignedOnly,
                                        child: Text('Belum Ada PA'),
                                      ),
                                      DropdownMenuItem(
                                        value:
                                            _AssignmentStatusFilter.assignedOnly,
                                        child: Text('Sudah Ada PA'),
                                      ),
                                      DropdownMenuItem(
                                        value: _AssignmentStatusFilter.all,
                                        child: Text('Semua'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _statusFilter = v);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${filtered.length} kandidat • ${_checkedRespondentIds.length} dipilih',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  TextButton(
                                    onPressed: filtered.isEmpty
                                        ? null
                                        : () {
                                            setState(() {
                                              final filteredIds = filtered
                                                  .map((c) => c.respondentId)
                                                  .toSet();
                                              if (_checkedRespondentIds
                                                  .containsAll(filteredIds)) {
                                                _checkedRespondentIds.removeAll(
                                                  filteredIds,
                                                );
                                              } else {
                                                _checkedRespondentIds.addAll(
                                                  filteredIds,
                                                );
                                              }
                                            });
                                          },
                                    child: const Text(
                                      'Pilih / Batal Hasil Filter',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                      ),
                      if (filtered.isEmpty)
                        const SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyStateView(
                            icon: Icons.filter_list_off_outlined,
                            title: 'Tidak Ada Mahasiswa Cocok',
                            subtitle:
                                'Sesuaikan filter prodi, konsentrasi, jenis kelas, angkatan, atau status penugasan.',
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          sliver: SliverList.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final c = filtered[index];
                              final checked = _checkedRespondentIds.contains(
                                c.respondentId,
                              );
                              return Card(
                                child: CheckboxListTile(
                                  value: checked,
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        _checkedRespondentIds.add(
                                          c.respondentId,
                                        );
                                      } else {
                                        _checkedRespondentIds.remove(
                                          c.respondentId,
                                        );
                                      }
                                    });
                                  },
                                  title: Text(
                                    '${c.fullName} (${c.nim})',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${c.concentrationName} • ${c.classType.dbValue} ${c.cohortYear}',
                                      ),
                                      if (c.hasActiveAdvisor)
                                        Text(
                                          'PA Saat Ini: ${c.activeAdvisorName ?? c.activeAdvisorId}',
                                          style: TextStyle(
                                            color: colors.brandSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ),
                                  secondary: c.hasActiveAdvisor
                                      ? IconButton(
                                          tooltip: 'Akhiri Penugasan Aktif',
                                          onPressed: _isMutating
                                              ? null
                                              : () => _unassignStudent(c),
                                          icon: const Icon(
                                            Icons.link_off_rounded,
                                          ),
                                        )
                                      : null,
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isMutating || _checkedRespondentIds.isEmpty
                          ? null
                          : () => _assignSelected(
                              targetAdvisor: selectedAdvisor,
                              allCandidates: allCandidates,
                            ),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        'Tugaskan ${_checkedRespondentIds.length} Mahasiswa ke ${selectedAdvisor.fullName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildHistoryView(
    BuildContext context,
    ThemeData theme,
    AdvisightColors colors,
  ) {
    final historyAsync = ref.watch(adminAssignmentHistoryProvider);
    return historyAsync.when(
      loading: () =>
          const LoadingStateView(message: 'Memuat riwayat penugasan PA...'),
      error: (err, _) => ErrorStateView(
        title: 'Riwayat Penugasan Belum Tersedia',
        message: err is Failure ? err.message : err.toString(),
        onRetry: () => ref.invalidate(adminAssignmentHistoryProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.history_rounded,
            title: 'Belum Ada Riwayat Penugasan',
            subtitle:
                'Seluruh penugasan aktif maupun perpindahan PA akan tercatat di sini.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminAssignmentHistoryProvider),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final h = items[index];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    '${h.studentName} (${h.studentNim})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'PA: ${h.advisorName}\n'
                    '${h.concentrationName} (${h.classType.dbValue}) • '
                    '${h.isActive ? "Aktif" : "Riwayat Selesai"}',
                  ),
                  isThreeLine: true,
                  trailing: StatusBadge(
                    label: h.isActive ? 'Aktif' : 'Histori',
                    color: h.isActive
                        ? colors.brandPrimary
                        : colors.brandSecondary,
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

class _AssignmentConfirmDialog extends StatefulWidget {
  const _AssignmentConfirmDialog({
    required this.targetAdvisorName,
    required this.selectedCount,
    required this.transferCount,
  });

  final String targetAdvisorName;
  final int selectedCount;
  final int transferCount;

  @override
  State<_AssignmentConfirmDialog> createState() =>
      _AssignmentConfirmDialogState();
}

class _AssignmentConfirmDialogState extends State<_AssignmentConfirmDialog> {
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Konfirmasi Penugasan Dosen PA'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dosen PA Tujuan: ${widget.targetAdvisorName}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text('Jumlah mahasiswa dipilih: ${widget.selectedCount}'),
          if (widget.transferCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Perhatian: ${widget.transferCount} mahasiswa sudah memiliki PA aktif dan akan dipindahkan (riwayat PA lama tetap disimpan).',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Catatan Penugasan (Opsional)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _noteCtrl.text.trim()),
          child: const Text('Konfirmasi Penugasan'),
        ),
      ],
    );
  }
}
