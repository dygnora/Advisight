import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';

/// Structured loading skeleton displayed while dashboard statistics load.
class DashboardSkeletonView extends StatelessWidget {
  const DashboardSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.advisightColors;

    return Semantics(
      label: 'Memuat ringkasan data dashboard mahasiswa...',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760 ? 3 : 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: List.generate(columns, (index) {
                  final width =
                      (constraints.maxWidth - (12 * (columns - 1))) / columns;
                  return SizedBox(
                    width: width,
                    child: _SkeletonCard(
                      height: 118,
                      tint: colors.surfaceSubtle,
                    ),
                  );
                }),
              );
            },
          ),
          const SizedBox(height: 16),
          _SkeletonCard(height: 150, tint: colors.surfaceSubtle),
          const SizedBox(height: 16),
          _SkeletonCard(height: 110, tint: colors.surfaceSubtle),
        ],
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.height, required this.tint});

  final double height;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: height - 32,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 20,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: 140,
                height: 18,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const Spacer(),
              Container(
                width: double.infinity,
                height: 12,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
