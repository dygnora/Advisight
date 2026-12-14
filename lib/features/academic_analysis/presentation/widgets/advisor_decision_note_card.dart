import 'package:flutter/material.dart';

import '../../../../core/theme/advisight_colors.dart';

/// Final governance note emphasizing that Advisight supports (and never
/// replaces) Academic Advisor (Dosen PA) professional judgment.
class AdvisorDecisionNoteCard extends StatelessWidget {
  const AdvisorDecisionNoteCard({super.key, required this.advisorDecisionNote});

  final String advisorDecisionNote;

  static const List<String> _principles = [
    'Hasil analisis perlu dipertimbangkan bersama pemahaman langsung Dosen PA terhadap situasi mahasiswa.',
    'Kategori prioritas Fuzzy Tsukamoto bukan keputusan otomatis mengenai sanksi atau tindakan akademik.',
    'Indikasi Forward Chaining bukan diagnosis maupun bukti penyebab pasti.',
    'Dosen PA tetap memiliki kewenangan penuh dalam menentukan bentuk pendampingan dan tindak lanjut.',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.advisightColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.gavel_outlined,
                  size: 18,
                  color: colors.brandPrimary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Catatan Keputusan untuk Dosen PA',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(advisorDecisionNote, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 10),
            for (final item in _principles)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• '),
                    Expanded(
                      child: Text(
                        item,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
