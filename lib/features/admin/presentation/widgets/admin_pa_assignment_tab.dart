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

enum _AssignmentStatusFilter { unassignedOnly, assignedOnly, all }

extension on _AssignmentStatusFilter {
  String get label {
    switch (this) {
      case _AssignmentStatusFilter.unassignedOnly:
        return 'Belum Ada PA';
      case _AssignmentStatusFilter.assignedOnly:
        return 'Sudah Ada PA';
      case _AssignmentStatusFilter.all:
        return 'Semua';
    }
  }
}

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
  bool _showAcademicFilters = false;
  bool _isMutating = false;

  final Set<String> _checkedRespondentIds = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _activeAcademicFilterCount {
    var count = 0;
    if (_selectedProdiId != null) count++;
    if (_selectedConcentrationId != null) count++;
    if (_selectedClassType != null) count++;
    if (_selectedCohortYear != null) count++;
    return count;
  }

  void _clearAcademicFilters() {
    setState(() {
      _selectedProdiId = null;
      _selectedConcentrationId = null;
      _selectedClassType = null;
      _selectedCohortYear = null;
    });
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
      setState(() => _checkedRespondentIds.clear());
      ref.invalidate(adminAssignmentCandidatesProvider);
      ref.invalidate(adminAssignmentHistoryProvider);
      ref.invalidate(adminAdvisorsListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: Text(
                'Berhasil menugaskan ${selectedCandidates.length} mahasiswa ke ${targetAdvisor.fullName}.',
              ),
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        final msg = e is Failure ? e.message : e.toString();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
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
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: Text('Penugasan aktif ${candidate.fullName} diakhiri.'),
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        final msg = e is Failure ? e.message : e.toString();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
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

            final scheme = theme.colorScheme;
            final cardSurface = theme.cardTheme.color ?? scheme.surface;
            final activeFilterCount = _activeAcademicFilterCount;
            final queryText = _searchCtrl.text.trim();

            return Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      ref.invalidate(adminAdvisorsListProvider);
                      ref.invalidate(adminAssignmentCandidatesProvider);
                    },
                    child: CustomScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Step 1: Prominent Dosen PA Tujuan card (zero clipped floating labels)
                                _TargetAdvisorCard(
                                  approvedAdvisors: approvedAdvisors,
                                  selectedAdvisor: selectedAdvisor,
                                  onChanged: (v) =>
                                      setState(() => _selectedAdvisorId = v),
                                ),
                                const SizedBox(height: 12),
                                // Step 2: Candidate filters & selection header
                                TextField(
                                  controller: _searchCtrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama atau NIM mahasiswa...',
                                    prefixIcon: const Icon(Icons.search_rounded),
                                    suffixIcon: queryText.isEmpty
                                        ? null
                                        : IconButton(
                                            tooltip: 'Hapus pencarian',
                                            onPressed: () =>
                                                setState(() => _searchCtrl.clear()),
                                            icon: const Icon(Icons.close_rounded),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (final status
                                          in _AssignmentStatusFilter.values) ...[
                                        Builder(
                                          builder: (context) {
                                            final isSelected =
                                                _statusFilter == status;
                                            return FilterChip(
                                              selected: isSelected,
                                              showCheckmark: true,
                                              checkmarkColor: scheme.onPrimary,
                                              color: WidgetStatePropertyAll(
                                                isSelected
                                                    ? scheme.primary
                                                    : cardSurface,
                                              ),
                                              selectedColor: scheme.primary,
                                              backgroundColor: cardSurface,
                                              side: BorderSide(
                                                color: isSelected
                                                    ? scheme.primary
                                                    : scheme.outline,
                                              ),
                                              labelStyle: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                                color: isSelected
                                                    ? scheme.onPrimary
                                                    : scheme.onSurface,
                                              ),
                                              label: Text(status.label),
                                              onSelected: (_) => setState(
                                                () => _statusFilter = status,
                                              ),
                                            );
                                          },
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      ActionChip(
                                        avatar: Icon(
                                          _showAcademicFilters
                                              ? Icons.expand_less_rounded
                                              : Icons.tune_rounded,
                                          size: 18,
                                          color: activeFilterCount > 0
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                        ),
                                        backgroundColor: activeFilterCount > 0
                                            ? scheme.primary
                                            : cardSurface,
                                        side: BorderSide(
                                          color: activeFilterCount > 0
                                              ? scheme.primary
                                              : scheme.outline,
                                        ),
                                        labelStyle: TextStyle(
                                          fontSize: 13,
                                          fontWeight: activeFilterCount > 0
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: activeFilterCount > 0
                                              ? scheme.onPrimary
                                              : scheme.onSurface,
                                        ),
                                        label: Text(
                                          activeFilterCount > 0
                                              ? 'Filter ($activeFilterCount)'
                                              : 'Filter Akademik',
                                        ),
                                        onPressed: () => setState(
                                          () => _showAcademicFilters =
                                              !_showAcademicFilters,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_showAcademicFilters) ...[
                                  const SizedBox(height: 10),
                                  _AcademicFilterPanel(
                                    prodiOptions: prodiOptions,
                                    concOptions: concOptions,
                                    yearOptions: yearOptions,
                                    selectedProdiId: _selectedProdiId,
                                    selectedConcentrationId:
                                        _selectedConcentrationId,
                                    selectedClassType: _selectedClassType,
                                    selectedCohortYear: _selectedCohortYear,
                                    activeCount: activeFilterCount,
                                    onProdiChanged: (v) => setState(() {
                                      _selectedProdiId = v;
                                      _selectedConcentrationId = null;
                                    }),
                                    onConcentrationChanged: (v) => setState(
                                      () => _selectedConcentrationId = v,
                                    ),
                                    onClassTypeChanged: (v) =>
                                        setState(() => _selectedClassType = v),
                                    onCohortYearChanged: (v) =>
                                        setState(() => _selectedCohortYear = v),
                                    onReset: _clearAcademicFilters,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      _checkedRespondentIds.isEmpty
                                          ? '${filtered.length} mahasiswa tersedia'
                                          : '${filtered.length} kandidat • ${_checkedRespondentIds.length} dipilih',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w500,
                                      ),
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
                                                  _checkedRespondentIds
                                                      .removeAll(filteredIds);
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
                                  'Sesuaikan kata kunci, status PA, atau filter akademik lainnya.',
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
                                return _StudentCandidateCard(
                                  candidate: c,
                                  checked: checked,
                                  isMutating: _isMutating,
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
                                  onUnassign: c.hasActiveAdvisor
                                      ? () => _unassignStudent(c)
                                      : null,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                // Contextual assignment action bar: visible ONLY when >= 1 student is checked.
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: _checkedRespondentIds.isEmpty
                      ? const SizedBox.shrink()
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                          decoration: BoxDecoration(
                            color: cardSurface,
                            border: Border(
                              top: BorderSide(color: colors.cardBorder),
                            ),
                          ),
                          child: SafeArea(
                            top: false,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${_checkedRespondentIds.length} dipilih → ${selectedAdvisor.fullName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _isMutating
                                          ? null
                                          : () => setState(
                                              () =>
                                                  _checkedRespondentIds.clear(),
                                            ),
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      child: const Text('Batal'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                FilledButton.icon(
                                  onPressed: _isMutating
                                      ? null
                                      : () => _assignSelected(
                                          targetAdvisor: selectedAdvisor,
                                          allCandidates: allCandidates,
                                        ),
                                  icon: _isMutating
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: scheme.onPrimary,
                                          ),
                                        )
                                      : const Icon(Icons.check_rounded),
                                  label: Text(
                                    'Tugaskan ${_checkedRespondentIds.length} Mahasiswa ke ${selectedAdvisor.fullName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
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
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(adminAssignmentHistoryProvider),
            child: ListView(
              children: const [
                SizedBox(height: 48),
                EmptyStateView(
                  icon: Icons.history_rounded,
                  title: 'Belum Ada Riwayat Penugasan',
                  subtitle:
                      'Seluruh penugasan aktif maupun perpindahan PA akan tercatat di sini.',
                ),
              ],
            ),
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

class _TargetAdvisorCard extends StatelessWidget {
  const _TargetAdvisorCard({
    required this.approvedAdvisors,
    required this.selectedAdvisor,
    required this.onChanged,
  });

  final List<AdminAdvisorAccount> approvedAdvisors;
  final AdminAdvisorAccount selectedAdvisor;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.school_outlined,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Dosen PA Aktif Tujuan',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                StatusBadge(
                  label: '${selectedAdvisor.activeStudentCount} Bimbingan',
                  color: colors.brandPrimary,
                  backgroundColor: colors.surfaceSubtle,
                  borderColor: colors.cardBorder,
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: selectedAdvisor.userId,
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.surfaceSubtle,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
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
              onChanged: onChanged,
            ),
            if (selectedAdvisor.email.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                selectedAdvisor.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AcademicFilterPanel extends StatelessWidget {
  const _AcademicFilterPanel({
    required this.prodiOptions,
    required this.concOptions,
    required this.yearOptions,
    required this.selectedProdiId,
    required this.selectedConcentrationId,
    required this.selectedClassType,
    required this.selectedCohortYear,
    required this.activeCount,
    required this.onProdiChanged,
    required this.onConcentrationChanged,
    required this.onClassTypeChanged,
    required this.onCohortYearChanged,
    required this.onReset,
  });

  final Map<String, String> prodiOptions;
  final Map<String, String> concOptions;
  final List<int> yearOptions;
  final String? selectedProdiId;
  final String? selectedConcentrationId;
  final ClassType? selectedClassType;
  final int? selectedCohortYear;
  final int activeCount;
  final ValueChanged<String?> onProdiChanged;
  final ValueChanged<String?> onConcentrationChanged;
  final ValueChanged<ClassType?> onClassTypeChanged;
  final ValueChanged<int?> onCohortYearChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filter Akademik Tambahan',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (activeCount > 0)
                  TextButton(
                    onPressed: onReset,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Reset Filter'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: prodiOptions.containsKey(selectedProdiId)
                  ? selectedProdiId
                  : null,
              decoration: const InputDecoration(
                labelText: 'Program Studi',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Semua Prodi'),
                ),
                ...prodiOptions.entries.map(
                  (e) => DropdownMenuItem<String?>(
                    value: e.key,
                    child: Text(
                      e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: onProdiChanged,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: concOptions.containsKey(selectedConcentrationId)
                  ? selectedConcentrationId
                  : null,
              decoration: const InputDecoration(
                labelText: 'Konsentrasi',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Semua Konsentrasi'),
                ),
                ...concOptions.entries.map(
                  (e) => DropdownMenuItem<String?>(
                    value: e.key,
                    child: Text(
                      e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: onConcentrationChanged,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<ClassType?>(
                    isExpanded: true,
                    initialValue: selectedClassType,
                    decoration: const InputDecoration(
                      labelText: 'Kelas',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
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
                    onChanged: onClassTypeChanged,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    isExpanded: true,
                    initialValue: yearOptions.contains(selectedCohortYear)
                        ? selectedCohortYear
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Angkatan',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua'),
                      ),
                      ...yearOptions.map(
                        (y) => DropdownMenuItem<int?>(
                          value: y,
                          child: Text('$y'),
                        ),
                      ),
                    ],
                    onChanged: onCohortYearChanged,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentCandidateCard extends StatelessWidget {
  const _StudentCandidateCard({
    required this.candidate,
    required this.checked,
    required this.isMutating,
    required this.onChanged,
    this.onUnassign,
  });

  final AdminAssignmentCandidate candidate;
  final bool checked;
  final bool isMutating;
  final ValueChanged<bool?> onChanged;
  final VoidCallback? onUnassign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.advisightColors;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(
          color: checked ? scheme.primary : colors.cardBorder,
          width: checked ? 1.5 : 1,
        ),
      ),
      child: CheckboxListTile(
        value: checked,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: isMutating ? null : onChanged,
        title: Text(
          '${candidate.fullName} (${candidate.nim})',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              '${candidate.concentrationName} • ${candidate.classType.dbValue} ${candidate.cohortYear}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (candidate.hasActiveAdvisor) ...[
              const SizedBox(height: 6),
              StatusBadge(
                label:
                    'PA: ${candidate.activeAdvisorName ?? candidate.activeAdvisorId}',
                color: colors.brandPrimary,
                backgroundColor: colors.surfaceSubtle,
                borderColor: colors.cardBorder,
              ),
            ],
          ],
        ),
        secondary: onUnassign != null
            ? IconButton(
                tooltip: 'Akhiri Penugasan Aktif',
                onPressed: isMutating ? null : onUnassign,
                icon: const Icon(Icons.link_off_rounded),
              )
            : null,
      ),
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
      content: SingleChildScrollView(
        child: Column(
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
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_noteCtrl.text.trim()),
          child: const Text('Konfirmasi Penugasan'),
        ),
      ],
    );
  }
}
