import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../forward_chaining/domain/config/default_knowledge_base.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../../students/domain/entities/data_completeness.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/services/academic_report_pdf_formatter.dart';
import 'pdf_font_loader.dart';

/// Generates native, multi-page A4 portrait PDF documents directly from an
/// already-evaluated [AcademicAnalysisReport] using Advisight's monochrome base
/// palette and contextual muted student status colors without exposing internal
/// algorithm formulas or raw inference logs.
class AcademicReportPdfBuilder {
  AcademicReportPdfBuilder({PdfFontLoader? fontLoader})
    : _fontLoader = fontLoader ?? PdfFontLoader();

  final PdfFontLoader _fontLoader;

  // Monochrome Design System PDF tokens
  static const _ink = PdfColor.fromInt(0xFF252525);
  static const _secondaryInk = PdfColor.fromInt(0xFF555555);
  static const _border = PdfColor.fromInt(0xFFE2E2DF);
  static const _borderStrong = PdfColor.fromInt(0xFFC8C8C4);
  static const _bgMain = PdfColor.fromInt(0xFFF7F7F5);

  // Contextual Student Status Modern Muted Palette (matching StudentStatusColorMapper Light)
  static const _sageAccent = PdfColor.fromInt(0xFF4F8A63);
  static const _sageBg = PdfColor.fromInt(0xFFEAF4EC);
  static const _sageFg = PdfColor.fromInt(0xFF28563A);

  static const _yellowAccent = PdfColor.fromInt(0xFFC18A24);
  static const _yellowBg = PdfColor.fromInt(0xFFFFF4DB);
  static const _yellowFg = PdfColor.fromInt(0xFF795515);

  static const _roseAccent = PdfColor.fromInt(0xFFC45B63);
  static const _roseBg = PdfColor.fromInt(0xFFFCEBED);
  static const _roseFg = PdfColor.fromInt(0xFF87343B);

  static const _neutralAccent = PdfColor.fromInt(0xFF777D85);
  static const _neutralBg = PdfColor.fromInt(0xFFEFF0F2);
  static const _neutralFg = PdfColor.fromInt(0xFF454A50);

  // Semantic System Error Palette (aligned with AppTheme.lightTheme error)
  static const _sysErrorAccent = PdfColor.fromInt(0xFFB3261E);
  static const _sysErrorBg = PdfColor.fromInt(0xFFF9DEDC);

  static const String mandatoryClosingStatement =
      'Laporan ini merupakan hasil analisis sistem pendukung keputusan dan sistem '
      'pakar yang digunakan sebagai bahan pertimbangan Dosen Pembimbing Akademik. '
      'Hasil analisis menunjukkan prioritas pendampingan dan indikasi permasalahan '
      'berdasarkan data yang tersedia, bukan diagnosis atau keputusan final. '
      'Keputusan dan tindakan pendampingan tetap berada pada kewenangan Dosen '
      'Pembimbing Akademik.';

  Future<Uint8List> buildPdf(
    AcademicAnalysisReport report, {
    KnowledgeBase? knowledgeBase,
    DateTime? generatedAt,
    PdfFontBundle? fontBundle,
    String? advisorName,
  }) async {
    final fonts = fontBundle ?? await _fontLoader.load();
    final kb = knowledgeBase ?? DefaultKnowledgeBase.simulationDraft;
    final createdAt = generatedAt ?? DateTime.now();

    String safe(String text) => AcademicReportPdfFormatter.formatTextForPdf(
      text,
      isRuneSupported: fonts.supportsRune,
    );

    final doc = pw.Document(
      theme: fonts.toThemeData(),
      title: safe('Laporan Analisis Akademik - ${report.student.fullName}'),
      author: 'Advisight',
      creator: 'Advisight Decision Support System',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(34, 28, 34, 28),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : _buildContinuationHeader(report.student, safe),
        footer: (context) => _buildRunningFooter(context, createdAt, safe),
        build: (context) => [
          _buildCoverBanner(report, createdAt, safe),
          pw.SizedBox(height: 12),
          _buildStudentIdentitySection(
            report.student,
            safe,
            advisorName: advisorName,
          ),
          pw.SizedBox(height: 12),
          _buildExecutiveSummarySection(report, safe),
          pw.SizedBox(height: 12),
          _buildAcademicIndicatorsSection(
            report.student,
            report.readiness,
            safe,
          ),
          pw.SizedBox(height: 14),
          ..._buildPrioritySection(report, safe),
          pw.SizedBox(height: 14),
          ..._buildIssuesAndRecommendationsSection(report, kb, safe),
          pw.SizedBox(height: 14),
          _buildClosingSection(createdAt, safe),
        ],
      ),
    );

    return doc.save();
  }

  _PdfStatusStyle _resolveStudentStatusStyle(AcademicAnalysisReport report) {
    final exec = report.fuzzyExecution;
    final result = report.fuzzyOutcome?.result;

    if (exec.isSuccess && result != null && result.priorityCategory != null) {
      return switch (result.priorityCategory!) {
        PriorityCategory.low => const _PdfStatusStyle(
          label: 'Aman',
          accent: _sageAccent,
          background: _sageBg,
          foreground: _sageFg,
        ),
        PriorityCategory.medium => const _PdfStatusStyle(
          label: 'Perlu Diperhatikan',
          accent: _yellowAccent,
          background: _yellowBg,
          foreground: _yellowFg,
        ),
        PriorityCategory.high => const _PdfStatusStyle(
          label: 'Prioritas Tinggi',
          accent: _roseAccent,
          background: _roseBg,
          foreground: _roseFg,
        ),
      };
    }

    return _PdfStatusStyle(
      label: exec.isNotReady ? 'Data Belum Lengkap' : 'Belum Dapat Dianalisis',
      accent: _neutralAccent,
      background: _neutralBg,
      foreground: _neutralFg,
    );
  }

  // ---------------------------------------------------------------------------
  // Continuation Header (Pages 2..N) & Running Footer
  // ---------------------------------------------------------------------------

  pw.Widget _buildContinuationHeader(
    StudentAnalysisReference student,
    String Function(String) safe,
  ) {
    final nimText =
        AcademicReportPdfFormatter.optionalField(student.nim) ?? 'Tanpa NIM';
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _ink, width: 1.0)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Row(
            children: [
              pw.Container(
                width: 16,
                height: 16,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: _ink,
                  borderRadius: pw.BorderRadius.circular(3.5),
                ),
                child: pw.Text(
                  'A',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
              pw.SizedBox(width: 6),
              pw.Text(
                safe('Advisight • Laporan Analisis Akademik Mahasiswa'),
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
          pw.Text(
            safe('${student.fullName} (NIM $nimText)'),
            style: const pw.TextStyle(fontSize: 8.2, color: _secondaryInk),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildRunningFooter(
    pw.Context context,
    DateTime generatedAt,
    String Function(String) safe,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 5),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _border)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            safe(
              'Advisight — Dokumen Pendukung Keputusan Dosen PA • ${AcademicReportPdfFormatter.formatDateTime(generatedAt)}',
            ),
            style: const pw.TextStyle(fontSize: 7.8, color: _secondaryInk),
          ),
          pw.Text(
            safe('Halaman ${context.pageNumber} dari ${context.pagesCount}'),
            style: pw.TextStyle(
              fontSize: 7.8,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Halaman 1 Cover Banner (Monochrome + Contextual Student Status Color)
  // ---------------------------------------------------------------------------

  pw.Widget _buildCoverBanner(
    AcademicAnalysisReport report,
    DateTime generatedAt,
    String Function(String) safe,
  ) {
    final analysisStatusText =
        AcademicReportPdfFormatter.overallStatusBadgeLabel(
          report.overallStatus,
        );
    final statusStyle = _resolveStudentStatusStyle(report);

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: statusStyle.background,
        border: pw.Border.all(color: statusStyle.accent, width: 1.0),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Container(
                      width: 30,
                      height: 30,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        color: _ink,
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Text(
                        'A',
                        style: pw.TextStyle(
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'ADVISIGHT',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: _secondaryInk,
                              letterSpacing: 1.2,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            'LAPORAN ANALISIS AKADEMIK MAHASISWA',
                            style: pw.TextStyle(
                              fontSize: 14.0,
                              fontWeight: pw.FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            'Smarter Insights, Better Guidance.',
                            style: pw.TextStyle(
                              fontSize: 8.6,
                              fontStyle: pw.FontStyle.italic,
                              color: _secondaryInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  _pillBadge(statusStyle.label, statusStyle.foreground, safe),
                  pw.SizedBox(height: 4),
                  _pillBadge(analysisStatusText, _ink, safe),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 9),
          pw.Container(height: 0.8, color: statusStyle.accent),
          pw.SizedBox(height: 6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                safe(
                  'Waktu Analisis: ${AcademicReportPdfFormatter.formatDateTime(report.analyzedAt)}',
                ),
                style: const pw.TextStyle(fontSize: 8.2, color: _secondaryInk),
              ),
              pw.Text(
                safe(
                  'Waktu Pembuatan PDF: ${AcademicReportPdfFormatter.formatDateTime(generatedAt)}',
                ),
                style: const pw.TextStyle(fontSize: 8.2, color: _secondaryInk),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 1 — IDENTITAS MAHASISWA
  // ---------------------------------------------------------------------------

  pw.Widget _buildStudentIdentitySection(
    StudentAnalysisReference s,
    String Function(String) safe, {
    String? advisorName,
  }) {
    final fields = <MapEntry<String, String>>[
      MapEntry('Nama Mahasiswa', s.fullName),
      MapEntry(
        'NIM',
        AcademicReportPdfFormatter.optionalField(s.nim) ?? 'Belum tersedia',
      ),
      if (AcademicReportPdfFormatter.hasMeaningfulValue(s.studyProgramName))
        MapEntry('Program Studi', s.studyProgramName.trim()),
      if (AcademicReportPdfFormatter.hasMeaningfulValue(s.concentrationName))
        MapEntry('Konsentrasi', s.concentrationName.trim()),
      if (s.cohortYear > 0) MapEntry('Angkatan', '${s.cohortYear}'),
      MapEntry('Kelas', s.classType.dbValue),
      if (AcademicReportPdfFormatter.hasMeaningfulValue(advisorName))
        MapEntry('Dosen PA', advisorName!.trim()),
    ];

    final rows = <pw.TableRow>[];
    for (var i = 0; i < fields.length; i += 2) {
      final left = fields[i];
      final right = i + 1 < fields.length ? fields[i + 1] : null;
      rows.add(
        pw.TableRow(
          children: [
            _identityCell(left.key, left.value, safe),
            if (right != null)
              _identityCell(right.key, right.value, safe)
            else
              pw.SizedBox(),
          ],
        ),
      );
    }

    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('1. Identitas Mahasiswa', _ink, safe),
            pw.Table(
              border: pw.TableBorder.all(color: _border),
              columnWidths: const {
                0: pw.FlexColumnWidth(1),
                1: pw.FlexColumnWidth(1),
              },
              children: rows,
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _identityCell(
    String label,
    String value,
    String Function(String) safe,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            safe(label),
            style: pw.TextStyle(
              fontSize: 7.8,
              fontWeight: pw.FontWeight.bold,
              color: _secondaryInk,
            ),
          ),
          pw.SizedBox(height: 1.5),
          pw.Text(
            safe(value),
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 2 — RINGKASAN EKSEKUTIF
  // ---------------------------------------------------------------------------

  pw.Widget _buildExecutiveSummarySection(
    AcademicAnalysisReport report,
    String Function(String) safe,
  ) {
    final overallLabel = AcademicReportPdfFormatter.overallStatusBadgeLabel(
      report.overallStatus,
    );
    final fuzzy = report.summary.fuzzyPerspective;
    final fc = report.summary.fcPerspective;
    final statusStyle = _resolveStudentStatusStyle(report);

    final priorityHeadline = fuzzy.isAvailable
        ? '${statusStyle.label} (Skor ${AcademicReportPdfFormatter.formatScore(fuzzy.finalScore)} / 100)'
        : _paStatusHeadline(report.fuzzyExecution, forPriority: true);

    final issuesHeadline = fc.isAvailable
        ? '${fc.derivedIndications.length} Indikasi & ${fc.recommendations.length} Rekomendasi Pendampingan'
        : _paStatusHeadline(report.fcExecution, forPriority: false);

    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('2. Ringkasan Analisis Akademik', _ink, safe),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(9),
              decoration: pw.BoxDecoration(
                color: _bgMain,
                border: pw.Border.all(color: _border),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    safe('Status Kelengkapan Analisis: $overallLabel'),
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  pw.Row(
                    children: [
                      _pillBadge(
                        'Prioritas: ${statusStyle.label}',
                        statusStyle.foreground,
                        safe,
                      ),
                      pw.SizedBox(width: 6),
                      _pillBadge(
                        'Permasalahan: ${report.fcExecution.status.label}',
                        _methodBadgeColor(report.fcExecution.status),
                        safe,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: statusStyle.background,
                      border: pw.Border.all(
                        color: statusStyle.accent,
                        width: 0.8,
                      ),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          safe('Prioritas Pendampingan'),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: statusStyle.foreground,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          safe(priorityHeadline),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          safe(
                            _concisePerspectiveText(
                              report.fuzzyExecution,
                              fuzzy.explanation,
                            ),
                          ),
                          style: const pw.TextStyle(
                            fontSize: 8.4,
                            color: _ink,
                            lineSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: _bgMain,
                      border: pw.Border.all(color: _borderStrong, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          safe('Analisis Permasalahan Akademik'),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          safe(issuesHeadline),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          safe(
                            _concisePerspectiveText(
                              report.fcExecution,
                              fc.explanation,
                            ),
                          ),
                          style: const pw.TextStyle(
                            fontSize: 8.4,
                            color: _ink,
                            lineSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _bgMain,
                border: pw.Border.all(color: _border),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    safe('Kesimpulan Terpadu'),
                    style: pw.TextStyle(
                      fontSize: 9.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    safe(report.summary.overallConclusion),
                    style: const pw.TextStyle(
                      fontSize: 8.6,
                      color: _ink,
                      lineSpacing: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    safe('Catatan Keputusan Dosen PA'),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _secondaryInk,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    safe(report.summary.advisorDecisionNote),
                    style: pw.TextStyle(
                      fontSize: 8.3,
                      fontStyle: pw.FontStyle.italic,
                      color: _secondaryInk,
                      lineSpacing: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _paStatusHeadline<T>(
    MethodExecutionOverview<T> execution, {
    required bool forPriority,
  }) {
    final subject = forPriority
        ? 'Prioritas Pendampingan'
        : 'Analisis Permasalahan Akademik';
    return switch (execution.status) {
      MethodAnalysisStatus.notReady => '$subject Belum Dapat Ditentukan',
      MethodAnalysisStatus.noResult => '$subject Belum Ditemukan',
      MethodAnalysisStatus.failed => '$subject Gagal Diproses',
      MethodAnalysisStatus.success => '$subject Tersedia',
    };
  }

  String _concisePerspectiveText<T>(
    MethodExecutionOverview<T> execution,
    String perspectiveExplanation,
  ) {
    if (execution.isNotReady) {
      return execution.readiness.summaryMessage;
    }
    return perspectiveExplanation;
  }

  PdfColor _methodBadgeColor(MethodAnalysisStatus status) {
    return switch (status) {
      MethodAnalysisStatus.success => _ink,
      MethodAnalysisStatus.notReady => _neutralFg,
      MethodAnalysisStatus.noResult => _neutralFg,
      MethodAnalysisStatus.failed => _sysErrorAccent,
    };
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 3 — INDIKATOR AKADEMIK
  // ---------------------------------------------------------------------------

  pw.Widget _buildAcademicIndicatorsSection(
    StudentAnalysisReference s,
    AcademicReadiness readiness,
    String Function(String) safe,
  ) {
    final questionnaireText = s.totalActiveQuestionsCount > 0
        ? '${s.answeredQuestionsCount} / ${s.totalActiveQuestionsCount} item aktif'
        : 'Belum tersedia';
    final questionnaireNote = s.totalActiveQuestionsCount > 0
        ? (s.answeredQuestionsCount == s.totalActiveQuestionsCount
              ? 'Seluruh item kuesioner terjawab (skala 1.00–4.00)'
              : 'Keterisian item kuesioner (skala 1.00–4.00)')
        : 'Data kuesioner tidak tersedia';

    final completenessIssues = <String>{
      ...readiness.fuzzyReadiness.issues,
      ...readiness.fcReadiness.issues,
    }.toList(growable: false);
    final completenessNote = readiness.isBothReady
        ? 'Seluruh indikator utama siap dianalisis'
        : (completenessIssues.isNotEmpty
              ? completenessIssues.join('; ')
              : 'Sebagian data belum lengkap');

    final rows = <List<String>>[
      [
        'Indeks Prestasi Kumulatif (IPK)',
        AcademicReportPdfFormatter.formatGpa(s.gpa),
        'Skala 0.00 – 4.00',
      ],
      [
        'Rata-rata Kehadiran',
        AcademicReportPdfFormatter.formatAttendance(s.attendanceAverage),
        s.completedSemesters > 0
            ? '${s.completedSemesters} semester tercatat (0% – 100%)'
            : 'Skala 0% – 100%',
      ],
      [
        'Keyakinan Diri Belajar (Self-Efficacy)',
        AcademicReportPdfFormatter.formatSelfEfficacy(s.selfEfficacyScore),
        'Skala efektif 1.00 – 4.00',
      ],
      ['Keterisian Kuesioner', questionnaireText, questionnaireNote],
      [
        'Status Kelengkapan Data',
        readiness.overallLabel,
        completenessNote,
      ],
    ];

    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('3. Indikator Akademik Utama', _ink, safe),
            pw.TableHelper.fromTextArray(
              headers: [
                safe('Indikator Akademik'),
                safe('Nilai Tercatat'),
                safe('Skala / Keterangan'),
              ],
              data: [
                for (final row in rows)
                  [safe(row[0]), safe(row[1]), safe(row[2])],
              ],
              headerStyle: pw.TextStyle(
                fontSize: 8.6,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerAlignments: const {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerLeft,
              },
              cellAlignments: const {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerLeft,
              },
              headerDecoration: const pw.BoxDecoration(color: _ink),
              oddRowDecoration: const pw.BoxDecoration(color: _bgMain),
              cellStyle: const pw.TextStyle(fontSize: 8.6, color: _ink),
              headerPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5.5,
              ),
              border: pw.TableBorder.all(color: _border),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.2),
                1: pw.FlexColumnWidth(1.4),
                2: pw.FlexColumnWidth(3.0),
              },
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 4 — KONDISI & PRIORITAS PENDAMPINGAN (NON-TEKNIS)
  // ---------------------------------------------------------------------------

  List<pw.Widget> _buildPrioritySection(
    AcademicAnalysisReport report,
    String Function(String) safe,
  ) {
    final exec = report.fuzzyExecution;
    final outcome = exec.outcome;
    final result = outcome?.result;
    final guidance = outcome?.guidance;
    final statusStyle = _resolveStudentStatusStyle(report);

    if (!exec.isSuccess || result == null) {
      final statusTitle = switch (exec.status) {
        MethodAnalysisStatus.notReady =>
          'Prioritas Pendampingan Belum Dapat Ditentukan',
        MethodAnalysisStatus.noResult =>
          'Prioritas Pendampingan Belum Dapat Diklasifikasikan',
        MethodAnalysisStatus.failed ||
        MethodAnalysisStatus.success => 'Analisis Prioritas Gagal Diproses',
      };
      final message = exec.isNotReady
          ? exec.readiness.summaryMessage
          : (exec.errorMessage ?? report.summary.fuzzyPerspective.explanation);

      return [
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionHeader(
                  '4. Kondisi & Prioritas Pendampingan',
                  _ink,
                  safe,
                ),
                _statusCard(
                  badgeText: exec.isFailed
                      ? 'Gagal Diproses'
                      : statusStyle.label,
                  badgeColor: exec.isFailed
                      ? _sysErrorAccent
                      : statusStyle.foreground,
                  backgroundColor: exec.isFailed
                      ? _sysErrorBg
                      : statusStyle.background,
                  borderColor: exec.isFailed
                      ? _sysErrorAccent
                      : statusStyle.accent,
                  title: statusTitle,
                  message: message,
                  bullets: exec.isNotReady ? exec.readiness.issues : const [],
                  safe: safe,
                ),
              ],
            ),
          ],
        ),
      ];
    }

    final scoreText = AcademicReportPdfFormatter.formatScore(result.finalScore);

    return [
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _sectionHeader('4. Kondisi & Prioritas Pendampingan', _ink, safe),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: statusStyle.background,
                  border: pw.Border.all(color: statusStyle.accent, width: 0.9),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                safe(
                                  'Skor Prioritas Pendampingan: $scoreText / 100',
                                ),
                                style: pw.TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _ink,
                                ),
                              ),
                              if (guidance != null) ...[
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  safe(
                                    '${guidance.headline} • ${guidance.urgencyFrame}',
                                  ),
                                  style: pw.TextStyle(
                                    fontSize: 8.8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: statusStyle.foreground,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        _pillBadge(
                          statusStyle.label,
                          statusStyle.foreground,
                          safe,
                        ),
                      ],
                    ),
                    if (result.finalScore != null) ...[
                      pw.SizedBox(height: 10),
                      _buildPriorityBandGauge(result.finalScore!, safe),
                    ],
                    if (guidance != null) ...[
                      pw.SizedBox(height: 8),
                      pw.Text(
                        safe(guidance.interpretation),
                        style: const pw.TextStyle(
                          fontSize: 8.8,
                          color: _ink,
                          lineSpacing: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      if (guidance != null &&
          (guidance.contributingFactors.isNotEmpty ||
              guidance.followUpSuggestions.isNotEmpty)) ...[
        pw.SizedBox(height: 8),
        pw.Wrap(
          children: [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _bgMain,
                border: pw.Border.all(color: _border),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (guidance.contributingFactors.isNotEmpty) ...[
                    pw.Text(
                      safe('Faktor Akademik yang Memengaruhi:'),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    for (final factor in guidance.contributingFactors)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3, left: 4),
                        child: pw.Text(
                          safe('• $factor'),
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: _ink,
                            lineSpacing: 1.35,
                          ),
                        ),
                      ),
                  ],
                  if (guidance.followUpSuggestions.isNotEmpty) ...[
                    if (guidance.contributingFactors.isNotEmpty)
                      pw.SizedBox(height: 6),
                    pw.Text(
                      safe('Panduan Pendampingan untuk Dosen PA:'),
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    for (final step in guidance.followUpSuggestions)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3, left: 4),
                        child: pw.Text(
                          safe('• $step'),
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: _ink,
                            lineSpacing: 1.35,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    ];
  }

  pw.Widget _buildPriorityBandGauge(
    double score,
    String Function(String) safe,
  ) {
    final clamped = score.clamp(0.0, 100.0);

    return pw.LayoutBuilder(
      builder: (context, constraints) {
        final barWidth = (constraints?.maxWidth ?? 480.0).clamp(120.0, 600.0);
        final markerLeft = ((clamped / 100.0) * barWidth - 4).clamp(
          0.0,
          barWidth - 8,
        );

        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: barWidth,
              height: 16,
              child: pw.Stack(
                alignment: pw.Alignment.centerLeft,
                children: [
                  pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 35,
                        child: pw.Container(height: 8, color: _sageAccent),
                      ),
                      pw.Expanded(
                        flex: 30,
                        child: pw.Container(height: 8, color: _yellowAccent),
                      ),
                      pw.Expanded(
                        flex: 35,
                        child: pw.Container(height: 8, color: _roseAccent),
                      ),
                    ],
                  ),
                  pw.Positioned(
                    left: markerLeft,
                    child: pw.Container(
                      width: 8,
                      height: 14,
                      decoration: pw.BoxDecoration(
                        color: _ink,
                        border: pw.Border.all(color: PdfColors.white, width: 1),
                        borderRadius: pw.BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 4),
            pw.SizedBox(
              width: barWidth,
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    safe('0 – 35 Aman'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _sageFg,
                    ),
                  ),
                  pw.Text(
                    safe('>35 – 65 Perlu Diperhatikan'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _yellowFg,
                    ),
                  ),
                  pw.Text(
                    safe('>65 – 100 Prioritas Tinggi'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _roseFg,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 5 — INDIKASI PERMASALAHAN & REKOMENDASI TINDAKAN (NON-TEKNIS)
  // ---------------------------------------------------------------------------

  List<pw.Widget> _buildIssuesAndRecommendationsSection(
    AcademicAnalysisReport report,
    KnowledgeBase kb,
    String Function(String) safe,
  ) {
    final exec = report.fcExecution;
    final outcome = exec.outcome;
    final result = outcome?.result;
    final perspective = report.summary.fcPerspective;

    if (exec.isNotReady) {
      return [
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionHeader(
                  '5. Indikasi Permasalahan & Rekomendasi Tindakan',
                  _ink,
                  safe,
                ),
                _statusCard(
                  badgeText: 'Data Belum Siap',
                  badgeColor: _neutralFg,
                  backgroundColor: _neutralBg,
                  borderColor: _neutralAccent,
                  title:
                      'Analisis Permasalahan Akademik Belum Dapat Dijalankan',
                  message: exec.readiness.summaryMessage,
                  bullets: exec.readiness.issues,
                  safe: safe,
                ),
              ],
            ),
          ],
        ),
      ];
    }

    if (exec.isNoResult) {
      return [
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionHeader(
                  '5. Indikasi Permasalahan & Rekomendasi Tindakan',
                  _ink,
                  safe,
                ),
                _statusCard(
                  badgeText: 'Tidak Ada Indikasi Khusus',
                  badgeColor: _ink,
                  backgroundColor: _bgMain,
                  borderColor: _borderStrong,
                  title: 'Belum Ada Indikasi Permasalahan Spesifik yang Terdeteksi',
                  message: 'Berdasarkan data yang tersedia, belum ditemukan pola indikasi permasalahan khusus. Hal ini tidak otomatis menyimpulkan mahasiswa bebas dari kendala akademik; konfirmasi langsung oleh Dosen PA tetap disarankan.',
                  bullets: perspective.conditionBullets,
                  safe: safe,
                ),
              ],
            ),
          ],
        ),
      ];
    }

    if (exec.isFailed || result == null) {
      return [
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _sectionHeader(
                  '5. Indikasi Permasalahan & Rekomendasi Tindakan',
                  _ink,
                  safe,
                ),
                _statusCard(
                  badgeText: 'Gagal Diproses',
                  badgeColor: _sysErrorAccent,
                  backgroundColor: _sysErrorBg,
                  borderColor: _sysErrorAccent,
                  title: 'Analisis Permasalahan Akademik Gagal Diproses',
                  message: exec.errorMessage ?? 'Terjadi kendala saat menyusun indikasi permasalahan dan rekomendasi pendampingan.',
                  safe: safe,
                ),
              ],
            ),
          ],
        ),
      ];
    }

    final indications = _extractIndicationEntries(result, perspective, kb);
    final recommendations = perspective.recommendations;

    return [
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                '5. Indikasi Permasalahan & Rekomendasi Tindakan',
                _ink,
                safe,
              ),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _bgMain,
                  border: pw.Border.all(color: _border),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      safe(
                        'Kondisi Akademik yang Teramati (${result.initialFacts.length}):',
                      ),
                      style: pw.TextStyle(
                        fontSize: 8.8,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    for (final code in result.initialFacts)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2, left: 4),
                        child: pw.Text(
                          safe('• ${kb.findFact(code)?.name ?? code}'),
                          style: const pw.TextStyle(fontSize: 8.4, color: _ink),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      if (indications.isNotEmpty) ...[
        pw.SizedBox(height: 10),
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  safe(
                    'Indikasi Permasalahan Akademik (${indications.length})',
                  ),
                  style: pw.TextStyle(
                    fontSize: 9.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                pw.SizedBox(height: 6),
                _buildPdfIndicationBlock(1, indications.first, safe),
              ],
            ),
          ],
        ),
        for (var i = 1; i < indications.length; i++) ...[
          pw.SizedBox(height: 7),
          _buildPdfIndicationBlock(i + 1, indications[i], safe),
        ],
      ],
      if (recommendations.isNotEmpty) ...[
        pw.SizedBox(height: 10),
        pw.Wrap(
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  safe(
                    'Rekomendasi Tindakan Pendampingan PA (${recommendations.length})',
                  ),
                  style: pw.TextStyle(
                    fontSize: 9.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                pw.SizedBox(height: 6),
                _buildPdfRecommendationBlock(1, recommendations.first, safe),
              ],
            ),
          ],
        ),
        for (var i = 1; i < recommendations.length; i++) ...[
          pw.SizedBox(height: 7),
          _buildPdfRecommendationBlock(i + 1, recommendations[i], safe),
        ],
      ],
    ];
  }

  List<_PdfIndicationEntry> _extractIndicationEntries(
    ForwardChainingResult result,
    ForwardChainingPerspectiveSummary perspective,
    KnowledgeBase kb,
  ) {
    final recByCode = {for (final r in perspective.recommendations) r.code: r};
    final list = <_PdfIndicationEntry>[];

    for (final code in result.derivedFacts) {
      final fact = kb.findFact(code);
      if (fact?.type != FactType.derived &&
          !(fact == null && !code.startsWith('GOAL_'))) {
        continue;
      }

      final supportingFacts = <String>{};
      final stage2Rules = <String>{};

      for (final iter in result.iterations) {
        if (iter.producedFacts.contains(code)) {
          supportingFacts.addAll(iter.matchedConditions);
        }
        if (iter.matchedConditions.contains(code)) {
          stage2Rules.add(iter.firedRuleCode);
        }
      }

      final relatedRecTitles = <String>[];
      for (final rec in recByCode.values) {
        if (rec.triggeredByRuleCodes.any(stage2Rules.contains)) {
          relatedRecTitles.add(rec.title);
        }
      }

      list.add(
        _PdfIndicationEntry(
          factCode: code,
          title: fact?.name ?? code,
          description: fact?.description ?? 'Indikasi kondisi akademik yang perlu mendapat perhatian Dosen PA.',
          supportingFactLabels: supportingFacts
              .map((c) => kb.findFact(c)?.name ?? c)
              .toList(growable: false),
          relatedRecTitles: relatedRecTitles,
        ),
      );
    }

    return list;
  }

  pw.Widget _buildPdfIndicationBlock(
    int index,
    _PdfIndicationEntry entry,
    String Function(String) safe,
  ) {
    return pw.Wrap(
      children: [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: _border),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                safe('Indikasi $index: ${entry.title}'),
                style: pw.TextStyle(
                  fontSize: 9.4,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                safe(entry.description),
                style: const pw.TextStyle(
                  fontSize: 8.5,
                  color: _ink,
                  lineSpacing: 1.35,
                ),
              ),
              if (entry.supportingFactLabels.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  safe(
                    'Kondisi Pendukung: ${entry.supportingFactLabels.join('; ')}',
                  ),
                  style: const pw.TextStyle(
                    fontSize: 8.2,
                    color: _secondaryInk,
                  ),
                ),
              ],
              if (entry.relatedRecTitles.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Text(
                  safe(
                    'Tindak Lanjut Terkait: ${entry.relatedRecTitles.join(' • ')}',
                  ),
                  style: pw.TextStyle(
                    fontSize: 8.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfRecommendationBlock(
    int index,
    FcRecommendationDigest rec,
    String Function(String) safe,
  ) {
    return pw.Wrap(
      children: [
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: _bgMain,
            border: pw.Border.all(color: _border),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      safe('$index. ${rec.title}'),
                      style: pw.TextStyle(
                        fontSize: 9.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                  ),
                  if (rec.category.trim().isNotEmpty) ...[
                    pw.SizedBox(width: 8),
                    _pillBadge(rec.category, _secondaryInk, safe),
                  ],
                ],
              ),
              if (rec.whyAppears.trim().isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  safe(rec.whyAppears),
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: _ink,
                    lineSpacing: 1.35,
                  ),
                ),
              ],
              if (rec.advisorSteps.isNotEmpty) ...[
                pw.SizedBox(height: 5),
                pw.Text(
                  safe('Langkah Pendampingan yang Dapat Dipertimbangkan PA:'),
                  style: pw.TextStyle(
                    fontSize: 8.4,
                    fontWeight: pw.FontWeight.bold,
                    color: _secondaryInk,
                  ),
                ),
                pw.SizedBox(height: 2.5),
                for (final step in rec.advisorSteps)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6, bottom: 2),
                    child: pw.Text(
                      safe('• $step'),
                      style: const pw.TextStyle(
                        fontSize: 8.4,
                        color: _ink,
                        lineSpacing: 1.3,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 6 — PENUTUP & CATATAN ETIS
  // ---------------------------------------------------------------------------

  pw.Widget _buildClosingSection(
    DateTime generatedAt,
    String Function(String) safe,
  ) {
    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('6. Penutup & Catatan Etis', _ink, safe),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(11),
              decoration: pw.BoxDecoration(
                color: _bgMain,
                border: pw.Border.all(color: _ink, width: 0.8),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    safe(mandatoryClosingStatement),
                    style: const pw.TextStyle(
                      fontSize: 8.7,
                      color: _ink,
                      lineSpacing: 1.4,
                    ),
                  ),
                  pw.SizedBox(height: 7),
                  pw.Text(
                    safe(
                      'Waktu Pembuatan Laporan: ${AcademicReportPdfFormatter.formatDateTime(generatedAt)}',
                    ),
                    style: pw.TextStyle(
                      fontSize: 8.2,
                      fontWeight: pw.FontWeight.bold,
                      color: _secondaryInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Shared Building Blocks
  // ---------------------------------------------------------------------------

  pw.Widget _sectionHeader(
    String title,
    PdfColor color,
    String Function(String) safe,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.only(left: 8, bottom: 2, top: 2),
      decoration: pw.BoxDecoration(
        border: pw.Border(left: pw.BorderSide(color: color, width: 3)),
      ),
      child: pw.Text(
        safe(title),
        style: pw.TextStyle(
          fontSize: 10.8,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  pw.Widget _pillBadge(
    String label,
    PdfColor color,
    String Function(String) safe,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: pw.BoxDecoration(
        color: color,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        safe(label),
        style: pw.TextStyle(
          fontSize: 7.9,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  pw.Widget _statusCard({
    required String badgeText,
    required PdfColor badgeColor,
    required PdfColor backgroundColor,
    required PdfColor borderColor,
    required String title,
    required String message,
    required String Function(String) safe,
    List<String> bullets = const [],
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: backgroundColor,
        border: pw.Border.all(color: borderColor, width: 0.8),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _pillBadge(badgeText, badgeColor, safe),
          pw.SizedBox(height: 6),
          pw.Text(
            safe(title),
            style: pw.TextStyle(
              fontSize: 9.4,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            safe(message),
            style: const pw.TextStyle(
              fontSize: 8.5,
              color: _ink,
              lineSpacing: 1.35,
            ),
          ),
          if (bullets.isNotEmpty) ...[
            pw.SizedBox(height: 5),
            for (final item in bullets)
              pw.Padding(
                padding: const pw.EdgeInsets.only(left: 6, bottom: 2),
                child: pw.Text(
                  safe('• $item'),
                  style: const pw.TextStyle(fontSize: 8.3, color: _ink),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PdfStatusStyle {
  const _PdfStatusStyle({
    required this.label,
    required this.accent,
    required this.background,
    required this.foreground,
  });

  final String label;
  final PdfColor accent;
  final PdfColor background;
  final PdfColor foreground;
}

class _PdfIndicationEntry {
  const _PdfIndicationEntry({
    required this.factCode,
    required this.title,
    required this.description,
    required this.supportingFactLabels,
    required this.relatedRecTitles,
  });

  final String factCode;
  final String title;
  final String description;
  final List<String> supportingFactLabels;
  final List<String> relatedRecTitles;
}
