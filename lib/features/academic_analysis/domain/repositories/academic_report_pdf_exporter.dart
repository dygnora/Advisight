import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../entities/academic_analysis_report.dart';
import '../entities/pdf_export_result.dart';

/// Contract for exporting an already-evaluated [AcademicAnalysisReport] into a
/// shareable/previewable PDF document on the active platform.
abstract interface class AcademicReportPdfExporter {
  Future<PdfExportResult> exportReport(
    AcademicAnalysisReport report, {
    KnowledgeBase? knowledgeBase,
    DateTime? generatedAt,
    String? advisorName,
  });
}
