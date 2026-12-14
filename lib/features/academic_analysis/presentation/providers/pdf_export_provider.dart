import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../data/services/academic_report_pdf_builder.dart';
import '../../data/services/pdf_font_loader.dart';
import '../../data/services/share_plus_pdf_exporter_impl.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/entities/pdf_export_result.dart';
import '../../domain/repositories/academic_report_pdf_exporter.dart';

final pdfFontLoaderProvider = Provider<PdfFontLoader>((ref) {
  return PdfFontLoader();
});

final academicReportPdfBuilderProvider = Provider<AcademicReportPdfBuilder>((
  ref,
) {
  return AcademicReportPdfBuilder(fontLoader: ref.watch(pdfFontLoaderProvider));
});

final academicReportPdfExporterProvider = Provider<AcademicReportPdfExporter>((
  ref,
) {
  return SharePlusPdfExporterImpl(
    pdfBuilder: ref.watch(academicReportPdfBuilderProvider),
  );
});

/// UI state for exporting an [AcademicAnalysisReport] to PDF, preventing
/// duplicate concurrent export invocations and exposing safe feedback.
class PdfExportState {
  const PdfExportState({
    this.isExporting = false,
    this.activeStudentId,
    this.lastResult,
    this.errorMessage,
  });

  final bool isExporting;
  final String? activeStudentId;
  final PdfExportResult? lastResult;
  final String? errorMessage;

  PdfExportState copyWith({
    bool? isExporting,
    String? activeStudentId,
    PdfExportResult? lastResult,
    String? errorMessage,
    bool clearLastResult = false,
    bool clearError = false,
  }) {
    return PdfExportState(
      isExporting: isExporting ?? this.isExporting,
      activeStudentId: activeStudentId ?? this.activeStudentId,
      lastResult: clearLastResult ? null : (lastResult ?? this.lastResult),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PdfExportController extends Notifier<PdfExportState> {
  @override
  PdfExportState build() => const PdfExportState();

  /// Exports [report] into a PDF document once at a time. Concurrent taps while
  /// [PdfExportState.isExporting] is true are ignored safely and return `null`.
  Future<PdfExportResult?> exportReport(
    AcademicAnalysisReport report, {
    KnowledgeBase? knowledgeBase,
  }) async {
    if (state.isExporting) return null;

    state = PdfExportState(
      isExporting: true,
      activeStudentId: report.student.respondentId,
    );

    try {
      final exporter = ref.read(academicReportPdfExporterProvider);
      final result = await exporter.exportReport(
        report,
        knowledgeBase: knowledgeBase,
      );
      if (!ref.mounted) return null;

      state = PdfExportState(
        isExporting: false,
        activeStudentId: report.student.respondentId,
        lastResult: result,
      );
      return result;
    } catch (error) {
      if (!ref.mounted) return null;

      state = PdfExportState(
        isExporting: false,
        activeStudentId: report.student.respondentId,
        errorMessage: _safeErrorMessage(error),
      );
      return null;
    }
  }

  String _safeErrorMessage(Object error) {
    if (error is Failure) return error.message;
    if (error is AppException) return error.message;
    return 'Ekspor PDF belum berhasil diselesaikan. Silakan coba lagi.';
  }
}

final pdfExportControllerProvider =
    NotifierProvider<PdfExportController, PdfExportState>(
      PdfExportController.new,
    );
