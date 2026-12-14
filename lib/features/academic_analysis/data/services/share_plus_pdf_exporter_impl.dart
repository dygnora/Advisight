import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/entities/pdf_export_result.dart';
import '../../domain/repositories/academic_report_pdf_exporter.dart';
import '../../domain/services/academic_report_pdf_formatter.dart';
import 'academic_report_pdf_builder.dart';

typedef TempDirectoryProvider = Future<Directory> Function();
typedef PlatformShareHandler = Future<ShareResult> Function(ShareParams params);

/// Generates PDF bytes via [AcademicReportPdfBuilder] and opens the native
/// platform share/preview sheet via `share_plus` using app-private temporary
/// storage (never public external storage or external remote APIs).
class SharePlusPdfExporterImpl implements AcademicReportPdfExporter {
  SharePlusPdfExporterImpl({
    AcademicReportPdfBuilder? pdfBuilder,
    TempDirectoryProvider? tempDirectoryProvider,
    PlatformShareHandler? shareHandler,
    this.isWebOverride,
  }) : _pdfBuilder = pdfBuilder ?? AcademicReportPdfBuilder(),
       _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory,
       _shareHandler = shareHandler ?? SharePlus.instance.share;

  final AcademicReportPdfBuilder _pdfBuilder;
  final TempDirectoryProvider _tempDirectoryProvider;
  final PlatformShareHandler _shareHandler;
  final bool? isWebOverride;

  @override
  Future<PdfExportResult> exportReport(
    AcademicAnalysisReport report, {
    KnowledgeBase? knowledgeBase,
    DateTime? generatedAt,
  }) async {
    final timestamp = generatedAt ?? DateTime.now();
    final fileName = AcademicReportPdfFormatter.buildReportFileName(
      report.student,
      timestamp,
    );

    final Uint8List bytes;
    try {
      bytes = await _pdfBuilder.buildPdf(
        report,
        knowledgeBase: knowledgeBase,
        generatedAt: timestamp,
      );
    } catch (_) {
      throw const ServerException(
        'Dokumen PDF gagal disusun dari data laporan saat ini. Silakan coba lagi.',
      );
    }

    if (bytes.isEmpty) {
      throw const ServerException(
        'Dokumen PDF kosong dan tidak dapat diekspor.',
      );
    }

    try {
      final isWeb = isWebOverride ?? kIsWeb;
      final XFile sharedFile;
      if (isWeb) {
        sharedFile = XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: fileName,
        );
      } else {
        final tempDir = await _tempDirectoryProvider();
        final file = File('${tempDir.path}${Platform.pathSeparator}$fileName');
        await file.writeAsBytes(bytes, flush: true);
        sharedFile = XFile(
          file.path,
          mimeType: 'application/pdf',
          name: fileName,
        );
      }

      final shareResult = await _shareHandler(
        ShareParams(
          files: [sharedFile],
          subject: 'Laporan Analisis Akademik Advisight - $fileName',
        ),
      );

      if (shareResult.status == ShareResultStatus.unavailable) {
        throw const ConfigurationException(
          'Fitur berbagi PDF tidak tersedia pada perangkat atau lingkungan ini.',
        );
      }

      return PdfExportResult(
        fileName: fileName,
        byteLength: bytes.length,
        channel: PdfDeliveryChannel.shareSheet,
        outcome: shareResult.status == ShareResultStatus.dismissed
            ? PdfDeliveryOutcome.dismissed
            : PdfDeliveryOutcome.shared,
        generatedAt: timestamp,
      );
    } on AppException {
      rethrow;
    } catch (_) {
      throw const ServerException(
        'Gagal membuka menu ekspor PDF perangkat. Silakan coba kembali.',
      );
    }
  }
}
