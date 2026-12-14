import 'dart:io';

import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/core/errors/app_exception.dart';
import 'package:advisight/features/academic_analysis/data/services/academic_report_pdf_builder.dart';
import 'package:advisight/features/academic_analysis/data/services/pdf_font_loader.dart';
import 'package:advisight/features/academic_analysis/data/services/share_plus_pdf_exporter_impl.dart';
import 'package:advisight/features/academic_analysis/domain/entities/pdf_export_result.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const validator = ValidateAcademicReadinessUseCase();
  final fixedTime = DateTime(2026, 12, 14, 16, 0);

  StudentAcademicProfile sampleProfile() {
    final readiness = validator(
      const AcademicMetricsInput(
        gpa: 2.30,
        assessmentStatus: AssessmentStatus.locked,
        completedSemesters: 4,
        attendanceAverage: 65.0,
        attendanceCompletionStatus: AttendanceStatus.complete,
        selfEfficacyScore: 2.10,
        answeredQuestionsCount: 16,
        totalActiveQuestionsCount: 16,
      ),
    );
    return StudentAcademicProfile(
      respondentId: 's1',
      respondentCode: 'RESP-1',
      fullName: 'Budi Santoso',
      nim: '220001/TI',
      classType: ClassType.reguler,
      cohortYear: 2022,
      studyProgramId: 'sp-1',
      studyProgramName: 'Teknik Informatika',
      concentrationId: 'c-1',
      concentrationName: 'Sistem Cerdas',
      gpa: 2.30,
      assessmentStatus: AssessmentStatus.locked,
      completedSemesters: 4,
      attendanceAverage: 65.0,
      attendanceCompletionStatus: AttendanceStatus.complete,
      selfEfficacyScore: 2.10,
      answeredQuestionsCount: 16,
      totalActiveQuestionsCount: 16,
      readiness: readiness,
    );
  }

  group('SharePlusPdfExporterImpl', () {
    test('writes sanitized PDF file to app-private temp storage and shares via SharePlus', () async {
      final tempDir = await Directory.systemTemp.createTemp('advisight_pdf_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      ShareParams? capturedParams;
      final exporter = SharePlusPdfExporterImpl(
        pdfBuilder: AcademicReportPdfBuilder(fontLoader: PdfFontLoader()),
        tempDirectoryProvider: () async => tempDir,
        isWebOverride: false,
        shareHandler: (params) async {
          capturedParams = params;
          return const ShareResult(
            'com.example.pdfviewer',
            ShareResultStatus.success,
          );
        },
      );

      final report = await RunAcademicAnalysisUseCase().call(
        sampleProfile(),
        analyzedAt: fixedTime,
      );

      final result = await exporter.exportReport(
        report,
        generatedAt: fixedTime,
      );

      expect(
        result.fileName,
        'Laporan_Analisis_Akademik_220001_TI_20261214_1600.pdf',
      );
      expect(result.byteLength, greaterThan(500));
      expect(result.channel, PdfDeliveryChannel.shareSheet);
      expect(result.outcome, PdfDeliveryOutcome.shared);

      expect(capturedParams, isNotNull);
      expect(capturedParams!.files, hasLength(1));
      final sharedXFile = capturedParams!.files!.first;
      expect(sharedXFile.mimeType, 'application/pdf');
      expect(
        sharedXFile.path,
        contains(SharePlusPdfExporterImpl.exportSubfolderName),
      );
      expect(sharedXFile.path.endsWith('.pdf'), isTrue);
      expect(await File(sharedXFile.path).exists(), isTrue);
    });

    test('cleans up stale PDF files so repeated exports do not accumulate on disk (FASE 6C)', () async {
      final tempDir = await Directory.systemTemp.createTemp('advisight_pdf_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final exporter = SharePlusPdfExporterImpl(
        tempDirectoryProvider: () async => tempDir,
        isWebOverride: false,
        shareHandler: (_) async =>
            const ShareResult('ok', ShareResultStatus.success),
      );

      final report = await RunAcademicAnalysisUseCase().call(
        sampleProfile(),
        analyzedAt: fixedTime,
      );

      await exporter.exportReport(report, generatedAt: fixedTime);
      await exporter.exportReport(
        report,
        generatedAt: fixedTime.add(const Duration(minutes: 5)),
      );

      final exportDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}${SharePlusPdfExporterImpl.exportSubfolderName}',
      );
      final remainingPdfs = await exportDir
          .list()
          .where((e) => e.path.endsWith('.pdf'))
          .toList();
      expect(remainingPdfs, hasLength(1));
    });

    test('returns dismissed outcome and removes staged file on unavailable/error', () async {
      final tempDir = await Directory.systemTemp.createTemp('advisight_pdf_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final exporter = SharePlusPdfExporterImpl(
        tempDirectoryProvider: () async => tempDir,
        isWebOverride: false,
        shareHandler: (_) async => ShareResult.unavailable,
      );

      final report = await RunAcademicAnalysisUseCase().call(
        sampleProfile(),
        analyzedAt: fixedTime,
      );

      // ShareResultStatus.unavailable must map to ConfigurationException & clean up staged file
      await expectLater(
        () => exporter.exportReport(report, generatedAt: fixedTime),
        throwsA(isA<ConfigurationException>()),
      );

      final exportDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}${SharePlusPdfExporterImpl.exportSubfolderName}',
      );
      final filesAfterFailure = await exportDir.list().toList();
      expect(filesAfterFailure, isEmpty);

      final dismissedExporter = SharePlusPdfExporterImpl(
        tempDirectoryProvider: () async => tempDir,
        isWebOverride: false,
        shareHandler: (_) async =>
            const ShareResult('', ShareResultStatus.dismissed),
      );
      final dismissed = await dismissedExporter.exportReport(
        report,
        generatedAt: fixedTime,
      );
      expect(dismissed.outcome, PdfDeliveryOutcome.dismissed);
    });

    test(
      'uses in-memory XFile on Web without querying temp directory',
      () async {
        var tempCalled = false;
        ShareParams? capturedParams;

        final exporter = SharePlusPdfExporterImpl(
          tempDirectoryProvider: () async {
            tempCalled = true;
            return Directory.systemTemp;
          },
          isWebOverride: true,
          shareHandler: (params) async {
            capturedParams = params;
            return const ShareResult('web', ShareResultStatus.success);
          },
        );

        final report = await RunAcademicAnalysisUseCase().call(
          sampleProfile(),
          analyzedAt: fixedTime,
        );

        final result = await exporter.exportReport(
          report,
          generatedAt: fixedTime,
        );
        expect(tempCalled, isFalse);
        expect(result.outcome, PdfDeliveryOutcome.shared);
        expect(capturedParams!.files!.first.mimeType, 'application/pdf');
      },
    );
  });
}
