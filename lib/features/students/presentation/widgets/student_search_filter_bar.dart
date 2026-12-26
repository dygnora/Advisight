import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/services/student_directory_filter_service.dart';
import '../providers/student_directory_providers.dart';

/// Compact search field (by student name or NIM) paired with a horizontally
/// scrollable 5-filter Material 3 chip strip.
class StudentSearchFilterBar extends ConsumerStatefulWidget {
  const StudentSearchFilterBar({
    super.key,
    required this.countsByFilter,
    required this.activeFilter,
  });

  final Map<StudentDirectoryFilter, int> countsByFilter;
  final StudentDirectoryFilter activeFilter;

  @override
  ConsumerState<StudentSearchFilterBar> createState() =>
      _StudentSearchFilterBarState();
}

class _StudentSearchFilterBarState
    extends ConsumerState<StudentSearchFilterBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(studentSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(studentSearchQueryProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    ref.listen<String>(studentSearchQueryProvider, (_, next) {
      if (_controller.text != next) {
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          textField: true,
          label: 'Cari mahasiswa berdasarkan nama atau NIM',
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onChanged: (value) =>
                ref.read(studentSearchQueryProvider.notifier).setQuery(value),
            decoration: InputDecoration(
              hintText: 'Cari nama mahasiswa atau NIM...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () =>
                          ref.read(studentSearchQueryProvider.notifier).clear(),
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final filter in StudentDirectoryFilter.values) ...[
                Builder(
                  builder: (context) {
                    final isSelected = widget.activeFilter == filter;
                    return FilterChip(
                      label: Text(
                        '${filter.label} (${widget.countsByFilter[filter] ?? 0})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected
                              ? scheme.onPrimary
                              : scheme.onSurface,
                        ),
                      ),
                      selected: isSelected,
                      showCheckmark: true,
                      checkmarkColor: scheme.onPrimary,
                      color: WidgetStatePropertyAll(
                        isSelected
                            ? scheme.primary
                            : (theme.cardTheme.color ?? scheme.surface),
                      ),
                      selectedColor: scheme.primary,
                      backgroundColor: theme.cardTheme.color ?? scheme.surface,
                      side: BorderSide(
                        color: isSelected ? scheme.primary : scheme.outline,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isSelected ? scheme.onPrimary : scheme.onSurface,
                      ),
                      onSelected: (_) => ref
                          .read(studentDirectoryFilterProvider.notifier)
                          .setFilter(filter),
                    );
                  },
                ),
                if (filter != StudentDirectoryFilter.values.last)
                  const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
