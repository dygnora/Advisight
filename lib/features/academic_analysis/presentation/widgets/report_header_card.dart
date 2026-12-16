import 'package:flutter/material.dart';

import '../../../../core/theme/student_status_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/priority_badge.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/entities/academic_analysis_report.dart';

/// Contextual PA-centric header card for [AcademicAnalysisReportScreen] styled
/// with the student's muted priority status tint.
class ReportHeaderCard extends StatelessWidget {
  const ReportHeaderCard({
    super.key,
    required this.report,
    required this.onBackToDetail,
    this.onRefreshAnalysis,
    this.onExportPdf,
    this.isExportingPdf = false,
  });

  final AcademicAnalysisReport report;
  final VoidCallback onBackToDetail;
  final VoidCallback? onRefreshAnalysis;
  final VoidCallback? onExportPdf;
  final bool isExportingPdf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final student = report.student;
    final fuzzyResult = report.fuzzyOutcome?.result;
    final fuzzyAvailable =
        report.fuzzyExecution.status == MethodAnalysisStatus.success &&
        fuzzyResult != null;
    final fuzzyIncomplete =
        report.fuzzyExecution.status == MethodAnalysisStatus.notReady;
    final fuzzyFailed =
        report.fuzzyExecution.status == MethodAnalysisStatus.failed ||
        report.fuzzyExecution.status == MethodAnalysisStatus.noResult;

    final heroVisual = StudentStatusColorMapper.fromPriority(
      category: fuzzyAvailable ? fuzzyResult.priorityCategory : null,
      brightness: theme.brightness,
      hasIncompleteData: fuzzyIncomplete,
      evaluationFailed: fuzzyFailed,
    );

    final (statusLabel, statusIcon) = switch (report.overallStatus) {
      OverallAnalysisStatus.complete => ('Lengkap', Icons.verified_outlined),
      OverallAnalysisStatus.partial => ('Parsial', Icons.tune_rounded),
      OverallAnalysisStatus.unavailable => (
        'Tidak Tersedia',
        Icons.hourglass_empty_rounded,
      ),
    };

    final metaParts = <String>[
      if (student.studyProgramName.trim().isNotEmpty &&
          student.studyProgramName != '-')
        student.studyProgramName,
      if (student.concentrationName.trim().isNotEmpty &&
          student.concentrationName != '-')
        student.concentrationName,
      'Angkatan ${student.cohortYear}',
    ];

    return Container(
      decoration: BoxDecoration(
        color: heroVisual.softBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: heroVisual.borderColor),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PriorityBadge(
                category: fuzzyAvailable ? fuzzyResult.priorityCategory : null,
                score: fuzzyAvailable ? fuzzyResult.finalScore : null,
                hasIncompleteData: fuzzyIncomplete,
                evaluationFailed: fuzzyFailed,
              ),
              StatusBadge(
                label: 'Status Analisis: $statusLabel',
                color: theme.colorScheme.onSurface,
                backgroundColor:
                    theme.cardTheme.color ?? theme.colorScheme.surface,
                borderColor: heroVisual.borderColor,
                icon: statusIcon,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_outlined,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    AppFormatters.formatDateTime(report.analyzedAt),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Laporan Analisis Akademik',
            style: theme.textTheme.labelLarge?.copyWith(
              color: heroVisual.foregroundColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            student.fullName,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'NIM ${student.nim} • ${metaParts.join(' • ')}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (onExportPdf != null)
                FilledButton.icon(
                  onPressed: isExportingPdf ? null : onExportPdf,
                  icon: isExportingPdf
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colorScheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(isExportingPdf ? 'Membuat PDF...' : 'Ekspor PDF'),
                ),
              if (onRefreshAnalysis != null)
                FilledButton.tonalIcon(
                  onPressed: onRefreshAnalysis,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Perbarui Analisis'),
                ),
              OutlinedButton.icon(
                onPressed: onBackToDetail,
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: const Text('Kembali ke Detail Mahasiswa'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
