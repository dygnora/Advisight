import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../forward_chaining/domain/config/default_knowledge_base.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../../domain/entities/academic_analysis_report.dart';
import '../../domain/services/academic_report_pdf_formatter.dart';
import 'pdf_font_loader.dart';

/// Generates native, multi-page A4 portrait PDF documents directly from an
/// already-evaluated [AcademicAnalysisReport] without re-running Fuzzy
/// Tsukamoto or Forward Chaining inference.
class AcademicReportPdfBuilder {
  AcademicReportPdfBuilder({PdfFontLoader? fontLoader})
    : _fontLoader = fontLoader ?? PdfFontLoader();

  final PdfFontLoader _fontLoader;

  // Advisight brand & semantic PDF colors (aligned with AdvisightColors.light)
  static const _brandPrimary = PdfColor.fromInt(0xFF1E3A5F);
  static const _brandSecondary = PdfColor.fromInt(0xFF0D9488);
  static const _brandAccent = PdfColor.fromInt(0xFFD97706);

  static const _priorityHigh = PdfColor.fromInt(0xFFDC2626);
  static const _priorityMedium = PdfColor.fromInt(0xFFD97706);
  static const _priorityLow = PdfColor.fromInt(0xFF15803D);
  static const _warning = PdfColor.fromInt(0xFFB45309);

  static const _slate = PdfColor.fromInt(0xFF475569);
  static const _ink = PdfColor.fromInt(0xFF0F172A);
  static const _border = PdfColor.fromInt(0xFFCBD5E1);
  static const _borderSoft = PdfColor.fromInt(0xFFE2E8F0);
  static const _bgPrimaryTint = PdfColor.fromInt(0xFFEEF3F9);
  static const _bgSecondaryTint = PdfColor.fromInt(0xFFF0FDFA);
  static const _bgWarningTint = PdfColor.fromInt(0xFFFFFBEB);
  static const _bgErrorTint = PdfColor.fromInt(0xFFFEF2F2);
  static const _bgNeutralTint = PdfColor.fromInt(0xFFF8FAFC);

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
          _buildStudentIdentitySection(report.student, safe),
          pw.SizedBox(height: 12),
          _buildExecutiveSummarySection(report, safe),
          pw.SizedBox(height: 12),
          _buildAcademicIndicatorsSection(report.student, safe),
          pw.SizedBox(height: 14),
          ..._buildFuzzySection(report, safe),
          pw.SizedBox(height: 14),
          ..._buildForwardChainingSection(report, kb, safe),
          pw.SizedBox(height: 14),
          ..._buildInferenceProcessDetailsSection(report, kb, safe),
          pw.SizedBox(height: 14),
          _buildClosingSection(createdAt, safe),
        ],
      ),
    );

    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Continuation Header (Pages 2..N) & Running Footer (Every Page)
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
        border: pw.Border(
          bottom: pw.BorderSide(color: _brandPrimary, width: 1.2),
        ),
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
                  color: _brandPrimary,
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
                  color: _brandPrimary,
                ),
              ),
            ],
          ),
          pw.Text(
            safe('${student.fullName} (NIM $nimText)'),
            style: const pw.TextStyle(fontSize: 8.2, color: _slate),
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
            style: const pw.TextStyle(fontSize: 7.8, color: _slate),
          ),
          pw.Text(
            safe('Halaman ${context.pageNumber} dari ${context.pagesCount}'),
            style: pw.TextStyle(
              fontSize: 7.8,
              fontWeight: pw.FontWeight.bold,
              color: _brandPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Halaman 1 Cover Banner
  // ---------------------------------------------------------------------------

  pw.Widget _buildCoverBanner(
    AcademicAnalysisReport report,
    DateTime generatedAt,
    String Function(String) safe,
  ) {
    final statusText = AcademicReportPdfFormatter.overallStatusBadgeLabel(
      report.overallStatus,
    );
    final statusColor = switch (report.overallStatus) {
      OverallAnalysisStatus.complete => _priorityLow,
      OverallAnalysisStatus.partial => _warning,
      OverallAnalysisStatus.unavailable => _priorityHigh,
    };

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _bgPrimaryTint,
        border: pw.Border.all(color: _brandPrimary, width: 1.1),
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
                        color: _brandPrimary,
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
                              color: _brandSecondary,
                              letterSpacing: 1.2,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            'LAPORAN ANALISIS AKADEMIK MAHASISWA',
                            style: pw.TextStyle(
                              fontSize: 14.5,
                              fontWeight: pw.FontWeight.bold,
                              color: _brandPrimary,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            'Smarter Insights, Better Guidance.',
                            style: pw.TextStyle(
                              fontSize: 8.8,
                              fontStyle: pw.FontStyle.italic,
                              color: _slate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              _pillBadge(statusText, statusColor, safe),
            ],
          ),
          pw.SizedBox(height: 9),
          pw.Container(height: 0.8, color: _border),
          pw.SizedBox(height: 6),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                safe(
                  'Waktu Analisis: ${AcademicReportPdfFormatter.formatDateTime(report.analyzedAt)}',
                ),
                style: const pw.TextStyle(fontSize: 8.3, color: _slate),
              ),
              pw.Text(
                safe(
                  'Waktu Pembuatan PDF: ${AcademicReportPdfFormatter.formatDateTime(generatedAt)}',
                ),
                style: const pw.TextStyle(fontSize: 8.3, color: _slate),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 1 — IDENTITAS MAHASISWA (Compact 2-Column Scan Grid)
  // ---------------------------------------------------------------------------

  pw.Widget _buildStudentIdentitySection(
    StudentAnalysisReference s,
    String Function(String) safe,
  ) {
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
            _sectionHeader('1. Identitas Mahasiswa', _brandPrimary, safe),
            pw.Table(
              border: pw.TableBorder.all(color: _borderSoft),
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
              color: _slate,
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

    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('2. Ringkasan Eksekutif', _brandPrimary, safe),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(9),
              decoration: pw.BoxDecoration(
                color: _bgNeutralTint,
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
                        'Fuzzy: ${report.fuzzyExecution.status.label}',
                        _statusColorFor(report.fuzzyExecution.status),
                        safe,
                      ),
                      pw.SizedBox(width: 6),
                      _pillBadge(
                        'FC: ${report.fcExecution.status.label}',
                        _statusColorFor(report.fcExecution.status),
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
                      color: _bgPrimaryTint,
                      border: pw.Border.all(color: _brandPrimary, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          safe('Perspektif Fuzzy Tsukamoto'),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: _brandPrimary,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          safe(fuzzy.headline),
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
                      color: _bgSecondaryTint,
                      border: pw.Border.all(color: _brandSecondary, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(5),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          safe('Perspektif Forward Chaining'),
                          style: pw.TextStyle(
                            fontSize: 9,
                            fontWeight: pw.FontWeight.bold,
                            color: _brandSecondary,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          safe(fc.headline),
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
                color: _bgNeutralTint,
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
                      color: _brandPrimary,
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
                      color: _slate,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    safe(report.summary.advisorDecisionNote),
                    style: pw.TextStyle(
                      fontSize: 8.3,
                      fontStyle: pw.FontStyle.italic,
                      color: _slate,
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

  /// Avoids repeating `summaryMessage` twice inside the executive card when
  /// [IntegratedSummaryBuilder] appends `Kekurangan: ...` onto an already
  /// issue-detailed `summaryMessage`.
  String _concisePerspectiveText<T>(
    MethodExecutionOverview<T> execution,
    String perspectiveExplanation,
  ) {
    if (execution.isNotReady) {
      return execution.readiness.summaryMessage;
    }
    return perspectiveExplanation;
  }

  PdfColor _statusColorFor(MethodAnalysisStatus status) {
    return switch (status) {
      MethodAnalysisStatus.success => _priorityLow,
      MethodAnalysisStatus.notReady => _warning,
      MethodAnalysisStatus.noResult => _brandPrimary,
      MethodAnalysisStatus.failed => _priorityHigh,
    };
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 3 — INDIKATOR AKADEMIK
  // ---------------------------------------------------------------------------

  pw.Widget _buildAcademicIndicatorsSection(
    StudentAnalysisReference s,
    String Function(String) safe,
  ) {
    final questionnaireText = s.totalActiveQuestionsCount > 0
        ? '${s.answeredQuestionsCount} / ${s.totalActiveQuestionsCount} item aktif'
        : 'Belum tersedia';
    final questionnaireNote = s.totalActiveQuestionsCount > 0
        ? (s.answeredQuestionsCount == s.totalActiveQuestionsCount
              ? 'Seluruh pertanyaan aktif terjawab (terpisah dari skor 1.00–4.00)'
              : 'Keterisian item kuesioner (terpisah dari skor 1.00–4.00)')
        : 'Data instrumen kuesioner tidak tersedia';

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
        'Academic Self-Efficacy',
        AcademicReportPdfFormatter.formatSelfEfficacy(s.selfEfficacyScore),
        'Skala efektif Likert 1.00 – 4.00',
      ],
      ['Rasio Keterisian Kuesioner', questionnaireText, questionnaireNote],
    ];

    return pw.Wrap(
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _sectionHeader('3. Indikator Akademik', _brandPrimary, safe),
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
              headerDecoration: const pw.BoxDecoration(color: _brandPrimary),
              oddRowDecoration: const pw.BoxDecoration(color: _bgNeutralTint),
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
  // BAGIAN 4 — HASIL FUZZY TSUKAMOTO
  // ---------------------------------------------------------------------------

  List<pw.Widget> _buildFuzzySection(
    AcademicAnalysisReport report,
    String Function(String) safe,
  ) {
    final exec = report.fuzzyExecution;
    final outcome = exec.outcome;
    final result = outcome?.result;
    final guidance = outcome?.guidance;

    if (!exec.isSuccess || result == null) {
      final statusTitle = switch (exec.status) {
        MethodAnalysisStatus.notReady =>
          'Evaluasi Fuzzy Tsukamoto Belum Dapat Dijalankan',
        MethodAnalysisStatus.noResult =>
          'Tidak Ada Aturan Fuzzy yang Aktif (∑αᵢ = 0)',
        MethodAnalysisStatus.failed || MethodAnalysisStatus.success =>
          'Evaluasi Fuzzy Tsukamoto Gagal Diproses',
      };
      final statusColor = _statusColorFor(exec.status);
      final bgColor = switch (exec.status) {
        MethodAnalysisStatus.notReady => _bgWarningTint,
        MethodAnalysisStatus.noResult => _bgPrimaryTint,
        MethodAnalysisStatus.failed ||
        MethodAnalysisStatus.success => _bgErrorTint,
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
                  '4. Hasil Fuzzy Tsukamoto (Prioritas Pendampingan)',
                  _brandPrimary,
                  safe,
                ),
                _statusCard(
                  badgeText: exec.status.label,
                  badgeColor: statusColor,
                  backgroundColor: bgColor,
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
    final categoryLabel = AcademicReportPdfFormatter.priorityLabel(
      result.priorityCategory,
    );
    final categoryColor = switch (result.priorityCategory) {
      PriorityCategory.high => _priorityHigh,
      PriorityCategory.medium => _priorityMedium,
      PriorityCategory.low => _priorityLow,
      null => _brandPrimary,
    };

    return [
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                '4. Hasil Fuzzy Tsukamoto (Prioritas Pendampingan)',
                _brandPrimary,
                safe,
              ),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: _bgPrimaryTint,
                  border: pw.Border.all(color: _brandPrimary, width: 0.9),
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
                                safe('Skor Prioritas Akhir: $scoreText / 100'),
                                style: pw.TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: pw.FontWeight.bold,
                                  color: _brandPrimary,
                                ),
                              ),
                              if (guidance != null) ...[
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  safe(
                                    '${guidance.subBandLabel} • ${guidance.urgencyFrame}',
                                  ),
                                  style: const pw.TextStyle(
                                    fontSize: 8.6,
                                    color: _slate,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _pillBadge(
                              'Prioritas $categoryLabel',
                              categoryColor,
                              safe,
                            ),
                            _pillBadge(
                              '${result.activeRules.length}/27 Rule Aktif (${result.configVersion})',
                              _brandPrimary,
                              safe,
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (result.finalScore != null) ...[
                      pw.SizedBox(height: 10),
                      _buildFuzzyPriorityGauge(result.finalScore!, safe),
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
      pw.SizedBox(height: 8),
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                safe('Nilai Input & Derajat Keanggotaan (Fuzzifikasi)'),
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandPrimary,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.TableHelper.fromTextArray(
                headers: [
                  safe('Variabel'),
                  safe('Nilai Input'),
                  safe('μ(Rendah)'),
                  safe('μ(Sedang)'),
                  safe('μ(Tinggi)'),
                ],
                data: [
                  [
                    safe('IPK'),
                    safe(
                      AcademicReportPdfFormatter.formatGpa(result.input.gpa),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.gpaMembership.low,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.gpaMembership.medium,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.gpaMembership.high,
                      ),
                    ),
                  ],
                  [
                    safe('Rata-rata Kehadiran'),
                    safe(
                      AcademicReportPdfFormatter.formatAttendance(
                        result.input.attendance,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.attendanceMembership.low,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.attendanceMembership.medium,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.attendanceMembership.high,
                      ),
                    ),
                  ],
                  [
                    safe('Academic Self-Efficacy (Skala 1–4)'),
                    safe(
                      AcademicReportPdfFormatter.formatSelfEfficacy(
                        result.input.selfEfficacy,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.selfEfficacyMembership.low,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.selfEfficacyMembership.medium,
                      ),
                    ),
                    safe(
                      AcademicReportPdfFormatter.formatMembership(
                        result.selfEfficacyMembership.high,
                      ),
                    ),
                  ],
                ],
                headerStyle: pw.TextStyle(
                  fontSize: 8.6,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerAlignments: const {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                },
                cellAlignments: const {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                },
                headerDecoration: const pw.BoxDecoration(color: _brandPrimary),
                oddRowDecoration: const pw.BoxDecoration(color: _bgNeutralTint),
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
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Wrap(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _bgNeutralTint,
              border: pw.Border.all(color: _border),
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  safe('Ringkasan Defuzzifikasi Tsukamoto'),
                  style: pw.TextStyle(
                    fontSize: 9.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandPrimary,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  safe(
                    '∑αᵢ = ${result.sumAlpha.toStringAsFixed(4)}   |   '
                    '∑(αᵢ·zᵢ) = ${result.sumAlphaZ.toStringAsFixed(4)}   |   '
                    'Skor Akhir (Z*) = $scoreText',
                  ),
                  style: pw.TextStyle(
                    fontSize: 8.8,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                if (guidance != null &&
                    guidance.followUpSuggestions.isNotEmpty) ...[
                  pw.SizedBox(height: 8),
                  pw.Text(
                    safe('Saran Tindak Lanjut (Berdasarkan Skor Fuzzy):'),
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _brandPrimary,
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
    ];
  }

  pw.Widget _buildFuzzyPriorityGauge(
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
                        child: pw.Container(height: 8, color: _priorityLow),
                      ),
                      pw.Expanded(
                        flex: 30,
                        child: pw.Container(height: 8, color: _priorityMedium),
                      ),
                      pw.Expanded(
                        flex: 35,
                        child: pw.Container(height: 8, color: _priorityHigh),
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
                    safe('0 – 35 Rendah'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _priorityLow,
                    ),
                  ),
                  pw.Text(
                    safe('>35 – 65 Sedang'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _priorityMedium,
                    ),
                  ),
                  pw.Text(
                    safe('>65 – 100 Tinggi'),
                    style: pw.TextStyle(
                      fontSize: 7.8,
                      fontWeight: pw.FontWeight.bold,
                      color: _priorityHigh,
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
  // BAGIAN 5 — HASIL FORWARD CHAINING (Fakta -> Rule -> Indikasi -> Rekomendasi)
  // ---------------------------------------------------------------------------

  List<pw.Widget> _buildForwardChainingSection(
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
                  '5. Hasil Forward Chaining (Indikasi Permasalahan Akademik)',
                  _brandSecondary,
                  safe,
                ),
                _statusCard(
                  badgeText: exec.status.label,
                  badgeColor: _warning,
                  backgroundColor: _bgWarningTint,
                  title: 'Evaluasi Forward Chaining Belum Dapat Dijalankan',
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
                  '5. Hasil Forward Chaining (Indikasi Permasalahan Akademik)',
                  _brandSecondary,
                  safe,
                ),
                _statusCard(
                  badgeText: 'Tidak Ada Rule Terpenuhi (Bukan Kegagalan)',
                  badgeColor: _brandPrimary,
                  backgroundColor: _bgPrimaryTint,
                  title: 'Belum Ada Indikasi Permasalahan dari Basis Pengetahuan Saat Ini',
                  message:
                      'Inferensi Forward Chaining berhasil dijalankan pada basis pengetahuan '
                      '${result?.kbVersion ?? kb.version}, namun tidak ada rule yang cocok '
                      'berdasarkan fakta awal yang tersedia. Hal ini tidak menyimpulkan '
                      'mahasiswa bebas dari permasalahan akademik; disarankan konfirmasi '
                      'langsung oleh Dosen PA.',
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
                  '5. Hasil Forward Chaining (Indikasi Permasalahan Akademik)',
                  _brandSecondary,
                  safe,
                ),
                _statusCard(
                  badgeText: 'Gagal Diproses',
                  badgeColor: _priorityHigh,
                  backgroundColor: _bgErrorTint,
                  title: 'Evaluasi Forward Chaining Gagal Diproses',
                  message: exec.errorMessage ?? 'Terjadi kendala teknis saat menjalankan Forward Chaining.',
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
    final firedRulesLabel = result.firedRuleCodes.isEmpty
        ? 'Tidak ada'
        : result.firedRuleCodes.join(', ');

    return [
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                '5. Hasil Forward Chaining (Indikasi Permasalahan Akademik)',
                _brandSecondary,
                safe,
              ),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(11),
                decoration: pw.BoxDecoration(
                  color: _bgSecondaryTint,
                  border: pw.Border.all(color: _brandSecondary, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        _pillBadge(
                          'Basis Pengetahuan ${result.kbVersion} (R01–R16)',
                          _brandSecondary,
                          safe,
                        ),
                        _pillBadge(
                          '${result.firedRuleCodes.length} Rule Terpicu',
                          _brandPrimary,
                          safe,
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      safe(
                        'Alur Inferensi: Fakta Awal (${result.initialFacts.length}) → Rule Terpicu (${result.firedRuleCodes.length}) → Indikasi (${indications.length}) → Rekomendasi PA (${recommendations.length})',
                      ),
                      style: pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                        color: _brandSecondary,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      safe(
                        'Fakta Awal yang Terbentuk (${result.initialFacts.length}):',
                      ),
                      style: pw.TextStyle(
                        fontSize: 8.8,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    for (final code in result.initialFacts)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2, left: 4),
                        child: pw.Text(
                          safe('• $code — ${kb.findFact(code)?.name ?? code}'),
                          style: const pw.TextStyle(fontSize: 8.4, color: _ink),
                        ),
                      ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      safe('Rule Terpicu: $firedRulesLabel'),
                      style: pw.TextStyle(
                        fontSize: 8.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _brandPrimary,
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
                    color: _brandSecondary,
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
                    color: _brandSecondary,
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

      final producerRules = <String>[];
      final supportingFacts = <String>{};
      final stage2Rules = <String>{};

      for (final iter in result.iterations) {
        if (iter.producedFacts.contains(code)) {
          producerRules.add(iter.firedRuleCode);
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
          description: fact?.description ?? 'Indikasi kondisi akademik teridentifikasi oleh aturan Forward Chaining.',
          producerRules: producerRules,
          supportingFactLabels: supportingFacts
              .map((c) => '$c (${kb.findFact(c)?.name ?? c})')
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
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      safe('Indikasi $index: ${entry.title}'),
                      style: pw.TextStyle(
                        fontSize: 9.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                  ),
                  if (entry.producerRules.isNotEmpty) ...[
                    pw.SizedBox(width: 8),
                    _pillBadge(
                      'Rule ${entry.producerRules.join(', ')}',
                      _brandSecondary,
                      safe,
                    ),
                  ],
                ],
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
                    'Fakta Pendukung: ${entry.supportingFactLabels.join('; ')}',
                  ),
                  style: const pw.TextStyle(fontSize: 8.2, color: _slate),
                ),
              ],
              if (entry.relatedRecTitles.isNotEmpty) ...[
                pw.SizedBox(height: 3),
                pw.Text(
                  safe(
                    'Rekomendasi Terkait: ${entry.relatedRecTitles.join(' • ')}',
                  ),
                  style: pw.TextStyle(
                    fontSize: 8.2,
                    fontWeight: pw.FontWeight.bold,
                    color: _brandSecondary,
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
            color: _bgNeutralTint,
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
                      safe('$index. ${rec.title} (${rec.category})'),
                      style: pw.TextStyle(
                        fontSize: 9.4,
                        fontWeight: pw.FontWeight.bold,
                        color: _brandPrimary,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  _pillBadge(
                    '${rec.code} • ${rec.triggeredByRuleCodes.join(', ')}',
                    _brandAccent,
                    safe,
                  ),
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
                    color: _slate,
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
  // BAGIAN 6 — DETAIL PROSES INFERENSI
  // ---------------------------------------------------------------------------

  List<pw.Widget> _buildInferenceProcessDetailsSection(
    AcademicAnalysisReport report,
    KnowledgeBase kb,
    String Function(String) safe,
  ) {
    final fuzzyResult = report.fuzzyOutcome?.result;
    final fcResult = report.fcOutcome?.result;

    final widgets = <pw.Widget>[];

    widgets.add(
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _sectionHeader('6. Detail Proses Inferensi', _brandPrimary, safe),
              pw.Text(
                safe('A. Jejak Aturan Fuzzy Tsukamoto'),
                style: pw.TextStyle(
                  fontSize: 9.6,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandPrimary,
                ),
              ),
              pw.SizedBox(height: 4),
              if (fuzzyResult == null)
                pw.Text(
                  safe(
                    report.fuzzyExecution.errorMessage ?? 'Detail proses Fuzzy Tsukamoto tidak tersedia pada laporan ini.',
                  ),
                  style: const pw.TextStyle(fontSize: 8.4, color: _slate),
                )
              else
                pw.Text(
                  safe(
                    'Menampilkan ${fuzzyResult.activeRules.length} aturan aktif (α > 0) '
                    'dari ${fuzzyResult.ruleEvaluations.length} kombinasi aturan:',
                  ),
                  style: const pw.TextStyle(fontSize: 8.4, color: _slate),
                ),
            ],
          ),
        ],
      ),
    );

    if (fuzzyResult != null) {
      if (fuzzyResult.activeRules.isEmpty) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Text(
              safe(
                'Tidak ada aturan Fuzzy Tsukamoto dengan alpha-predikat > 0.',
              ),
              style: const pw.TextStyle(fontSize: 8.4, color: _slate),
            ),
          ),
        );
      } else {
        widgets.add(pw.SizedBox(height: 6));
        widgets.add(
          pw.TableHelper.fromTextArray(
            headers: [
              safe('Rule'),
              safe('Ekspresi Aturan'),
              safe('α-Predikat'),
              safe('Nilai z'),
              safe('α·z'),
            ],
            data: [
              for (final eval in fuzzyResult.activeRules)
                [
                  safe('R${eval.rule.ruleNumber}'),
                  safe(eval.rule.expression),
                  safe(eval.alphaPredicate.toStringAsFixed(4)),
                  safe(AcademicReportPdfFormatter.formatCrispZ(eval.crispZ)),
                  safe(eval.weightedContribution.toStringAsFixed(4)),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            cellAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            headerDecoration: const pw.BoxDecoration(color: _brandPrimary),
            oddRowDecoration: const pw.BoxDecoration(color: _bgNeutralTint),
            cellStyle: const pw.TextStyle(fontSize: 8.1, color: _ink),
            headerPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4.5,
            ),
            border: pw.TableBorder.all(color: _border),
            columnWidths: const {
              0: pw.FlexColumnWidth(0.65),
              1: pw.FlexColumnWidth(3.85),
              2: pw.FlexColumnWidth(0.95),
              3: pw.FlexColumnWidth(0.75),
              4: pw.FlexColumnWidth(0.95),
            },
          ),
        );
        widgets.add(pw.SizedBox(height: 6));
        widgets.add(
          pw.Text(
            safe(
              'Defuzzifikasi Z* = ∑(αᵢ·zᵢ) / ∑αᵢ = '
              '${fuzzyResult.sumAlphaZ.toStringAsFixed(4)} / '
              '${fuzzyResult.sumAlpha.toStringAsFixed(4)} = '
              '${AcademicReportPdfFormatter.formatScore(fuzzyResult.finalScore)}',
            ),
            style: pw.TextStyle(
              fontSize: 8.6,
              fontWeight: pw.FontWeight.bold,
              color: _brandPrimary,
            ),
          ),
        );
      }
    }

    widgets.add(pw.SizedBox(height: 10));
    widgets.add(
      pw.Wrap(
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                safe('B. Jejak Inferensi Forward Chaining'),
                style: pw.TextStyle(
                  fontSize: 9.6,
                  fontWeight: pw.FontWeight.bold,
                  color: _brandSecondary,
                ),
              ),
              pw.SizedBox(height: 4),
              if (fcResult == null)
                pw.Text(
                  safe(
                    report.fcExecution.errorMessage ?? 'Detail proses Forward Chaining tidak tersedia pada laporan ini.',
                  ),
                  style: const pw.TextStyle(fontSize: 8.4, color: _slate),
                )
              else
                _keyValueTable([
                  [
                    'Fakta Awal (${fcResult.initialFacts.length})',
                    fcResult.initialFacts.isEmpty
                        ? '-'
                        : fcResult.initialFacts.join(', '),
                  ],
                  [
                    'Fakta Turunan (${fcResult.derivedFacts.length})',
                    fcResult.derivedFacts.isEmpty
                        ? '-'
                        : fcResult.derivedFacts.join(', '),
                  ],
                  [
                    'Working Memory Akhir (${fcResult.finalWorkingMemory.length})',
                    fcResult.finalWorkingMemory.isEmpty
                        ? '-'
                        : fcResult.finalWorkingMemory.join(', '),
                  ],
                ], safe),
            ],
          ),
        ],
      ),
    );

    if (fcResult != null) {
      if (fcResult.iterations.isEmpty) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6),
            child: pw.Text(
              safe(
                'Tidak ada iterasi aturan yang terpenuhi pada Forward Chaining.',
              ),
              style: const pw.TextStyle(fontSize: 8.4, color: _slate),
            ),
          ),
        );
      } else {
        widgets.add(pw.SizedBox(height: 6));
        widgets.add(
          pw.TableHelper.fromTextArray(
            headers: [
              safe('Iterasi'),
              safe('Rule'),
              safe('Kondisi Terpenuhi'),
              safe('Fakta Baru yang Dihasilkan'),
            ],
            data: [
              for (final iter in fcResult.iterations)
                [
                  safe('#${iter.iterationNumber}'),
                  safe('${iter.firedRuleCode} (${iter.firedRuleName})'),
                  safe(iter.matchedConditions.join(' ∧ ')),
                  safe(
                    iter.producedFacts.isNotEmpty
                        ? iter.producedFacts.join(', ')
                        : '[] (Rule aktif, tetapi fakta tujuan sudah ada di Working Memory)',
                  ),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
            },
            cellAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
            },
            headerDecoration: const pw.BoxDecoration(color: _brandSecondary),
            oddRowDecoration: const pw.BoxDecoration(color: _bgNeutralTint),
            cellStyle: const pw.TextStyle(fontSize: 8.1, color: _ink),
            headerPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4.5,
            ),
            border: pw.TableBorder.all(color: _border),
            columnWidths: const {
              0: pw.FlexColumnWidth(0.65),
              1: pw.FlexColumnWidth(1.95),
              2: pw.FlexColumnWidth(2.15),
              3: pw.FlexColumnWidth(2.25),
            },
          ),
        );
      }

      if (fcResult.recommendations.isNotEmpty) {
        widgets.add(pw.SizedBox(height: 8));
        widgets.add(
          pw.TableHelper.fromTextArray(
            headers: [
              safe('Kode'),
              safe('Rekomendasi'),
              safe('Rule Pemicu'),
              safe('Fakta Pendukung'),
            ],
            data: [
              for (final rec in fcResult.recommendations)
                [
                  safe(rec.recommendation.code),
                  safe(rec.recommendation.title),
                  safe(rec.triggeredByRuleCodes.join(', ')),
                  safe(
                    rec.supportingFactCodes
                        .map((c) => '$c (${kb.findFact(c)?.name ?? c})')
                        .join('; '),
                  ),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontSize: 8.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerAlignments: const {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
            },
            headerDecoration: const pw.BoxDecoration(color: _brandSecondary),
            oddRowDecoration: const pw.BoxDecoration(color: _bgNeutralTint),
            cellStyle: const pw.TextStyle(fontSize: 8.1, color: _ink),
            headerPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 4.5,
            ),
            border: pw.TableBorder.all(color: _border),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.05),
              1: pw.FlexColumnWidth(1.75),
              2: pw.FlexColumnWidth(0.90),
              3: pw.FlexColumnWidth(2.30),
            },
          ),
        );
      }
    }

    return widgets;
  }

  // ---------------------------------------------------------------------------
  // BAGIAN 7 — PENUTUP & CATATAN ETIS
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
            _sectionHeader('7. Penutup & Catatan Etis', _brandPrimary, safe),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(11),
              decoration: pw.BoxDecoration(
                color: _bgNeutralTint,
                border: pw.Border.all(color: _brandPrimary, width: 0.8),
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
                      color: _slate,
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
        border: pw.Border.all(color: badgeColor, width: 0.8),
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

  pw.Widget _keyValueTable(
    List<List<String>> rows,
    String Function(String) safe,
  ) {
    return pw.Table(
      border: pw.TableBorder.all(color: _borderSoft),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(4.5),
      },
      children: [
        for (final r in rows)
          pw.TableRow(
            children: [
              pw.Container(
                color: _bgNeutralTint,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  safe(r[0]),
                  style: pw.TextStyle(
                    fontSize: 8.4,
                    fontWeight: pw.FontWeight.bold,
                    color: _slate,
                  ),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.Text(
                  safe(r[1]),
                  style: const pw.TextStyle(fontSize: 8.4, color: _ink),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _PdfIndicationEntry {
  const _PdfIndicationEntry({
    required this.factCode,
    required this.title,
    required this.description,
    required this.producerRules,
    required this.supportingFactLabels,
    required this.relatedRecTitles,
  });

  final String factCode;
  final String title;
  final String description;
  final List<String> producerRules;
  final List<String> supportingFactLabels;
  final List<String> relatedRecTitles;
}
