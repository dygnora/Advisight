import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:advisight/core/constants/app_constants.dart';
import 'package:advisight/features/academic_analysis/data/services/academic_report_pdf_builder.dart';
import 'package:advisight/features/academic_analysis/data/services/pdf_font_loader.dart';
import 'package:advisight/features/academic_analysis/domain/entities/academic_analysis_report.dart';
import 'package:advisight/features/academic_analysis/domain/services/academic_report_pdf_formatter.dart';
import 'package:advisight/features/academic_analysis/domain/usecases/run_academic_analysis_usecase.dart';
import 'package:advisight/features/forward_chaining/domain/config/default_knowledge_base.dart';
import 'package:advisight/features/forward_chaining/domain/config/fact_threshold_config.dart';
import 'package:advisight/features/forward_chaining/domain/entities/fc_models.dart';
import 'package:advisight/features/forward_chaining/domain/usecases/evaluate_forward_chaining_usecase.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/config/tsukamoto_config.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import 'package:advisight/features/fuzzy_tsukamoto/domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';
import 'package:advisight/features/students/domain/entities/data_completeness.dart';
import 'package:advisight/features/students/domain/entities/student_academic_profile.dart';
import 'package:advisight/features/students/domain/usecases/validate_academic_readiness_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingFuzzyUseCase extends EvaluateFuzzyTsukamotoUseCase {
  @override
  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    throw StateError('Simulasi error Fuzzy');
  }
}

class _ThrowingFcUseCase extends EvaluateForwardChainingUseCase {
  @override
  FcAnalysisOutcome call(
    StudentAcademicProfile profile, {
    KnowledgeBase? overrideKnowledgeBase,
    FactThresholdConfig? overrideThresholds,
    DateTime? evaluatedAt,
  }) {
    throw StateError('Simulasi error Forward Chaining');
  }
}

/// Counts `/Type /Page` entries in a generated PDF byte stream.
int countPdfPages(Uint8List bytes) {
  final raw = latin1.decode(bytes, allowInvalid: true);
  return RegExp(r'/Type\s*/Page\b').allMatches(raw).length;
}

/// Extracts literal ASCII/Latin-1 text operators from zlib-compressed
/// `package:pdf` content streams when rendered with Type1 Helvetica fallback.
String extractPdfContentText(Uint8List bytes) {
  final buffer = StringBuffer();
  var index = 0;
  final streamMarker = ascii.encode('stream');
  final endStreamMarker = ascii.encode('endstream');

  while (index < bytes.length - streamMarker.length) {
    final streamPos = _indexOfBytes(bytes, streamMarker, index);
    if (streamPos == -1) break;

    var dataStart = streamPos + streamMarker.length;
    if (dataStart < bytes.length && bytes[dataStart] == 0x0D) dataStart++;
    if (dataStart < bytes.length && bytes[dataStart] == 0x0A) dataStart++;

    final endPos = _indexOfBytes(bytes, endStreamMarker, dataStart);
    if (endPos == -1) break;

    var dataEnd = endPos;
    if (dataEnd > dataStart && bytes[dataEnd - 1] == 0x0A) dataEnd--;
    if (dataEnd > dataStart && bytes[dataEnd - 1] == 0x0D) dataEnd--;

    final slice = bytes.sublist(dataStart, dataEnd);
    try {
      final decoded = zlib.decode(slice);
      final textStream = latin1.decode(decoded, allowInvalid: true);
      for (final match in RegExp(
        r'\((?:\\.|[^\\)])*\)',
      ).allMatches(textStream)) {
        final rawLiteral = match.group(0)!;
        final inner = rawLiteral
            .substring(1, rawLiteral.length - 1)
            .replaceAll(r'\(', '(')
            .replaceAll(r'\)', ')')
            .replaceAll(r'\\', r'\');
        buffer.write(inner);
      }
      buffer.writeln();
    } catch (_) {
      // Non-content stream (e.g. font/ICC metadata) — ignore safely.
    }

    index = endPos + endStreamMarker.length;
  }

  return buffer.toString();
}

int _indexOfBytes(Uint8List haystack, List<int> needle, int start) {
  for (var i = start; i <= haystack.length - needle.length; i++) {
    var matched = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}

String compact(String raw) => raw.replaceAll(RegExp(r'\s+'), '');

Matcher containsCompact(String expected) => predicate<String>(
  (actual) => compact(actual).contains(compact(expected)),
  'contains compact "$expected"',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const validator = ValidateAcademicReadinessUseCase();
  final fixedAnalyzedAt = DateTime(2026, 12, 14, 14, 30);
  final fixedGeneratedAt = DateTime(2026, 12, 14, 15, 45);
  final fontLoader = PdfFontLoader();
  final builder = AcademicReportPdfBuilder(fontLoader: fontLoader);

  StudentAcademicProfile makeProfile({
    String id = 's1',
    String name = 'Budi Santoso',
    String nim = '220001',
    String studyProgram = 'Teknik Informatika',
    String concentration = 'Sistem Cerdas',
    int cohortYear = 2022,
    double? gpa = 2.30,
    double? attendance = 65.0,
    AttendanceStatus attStatus = AttendanceStatus.complete,
    int completedSemesters = 4,
    double? selfEfficacy = 2.10,
    AssessmentStatus? assessmentStatus = AssessmentStatus.locked,
    int answered = 16,
    int totalActive = 16,
    AcademicReadiness? overrideReadiness,
  }) {
    final readiness =
        overrideReadiness ??
        validator(
          AcademicMetricsInput(
            gpa: gpa,
            assessmentStatus: assessmentStatus,
            completedSemesters: completedSemesters,
            attendanceAverage: attendance,
            attendanceCompletionStatus: attStatus,
            selfEfficacyScore: selfEfficacy,
            answeredQuestionsCount: answered,
            totalActiveQuestionsCount: totalActive,
          ),
        );

    return StudentAcademicProfile(
      respondentId: id,
      respondentCode: 'RESP-$id',
      fullName: name,
      nim: nim,
      classType: ClassType.reguler,
      cohortYear: cohortYear,
      studyProgramId: 'sp-1',
      studyProgramName: studyProgram,
      concentrationId: 'c-1',
      concentrationName: concentration,
      gpa: gpa,
      assessmentStatus: assessmentStatus,
      completedSemesters: completedSemesters,
      attendanceAverage: attendance,
      attendanceCompletionStatus: attStatus,
      selfEfficacyScore: selfEfficacy,
      answeredQuestionsCount: answered,
      totalActiveQuestionsCount: totalActive,
      readiness: readiness,
    );
  }

  group('AcademicReportPdfFormatter', () {
    test('sanitizes unsafe filename characters and preserves structure', () {
      const student = StudentAnalysisReference(
        respondentId: 'r-1',
        respondentCode: 'RESP-1',
        fullName: 'Aulia Putri',
        nim: '22/TI:001*?',
        studyProgramName: 'Teknik Informatika',
        concentrationName: 'RPL',
        cohortYear: 2022,
        classType: ClassType.reguler,
        completedSemesters: 4,
        answeredQuestionsCount: 16,
        totalActiveQuestionsCount: 16,
      );

      final name = AcademicReportPdfFormatter.buildReportFileName(
        student,
        fixedGeneratedAt,
      );

      expect(name, 'Laporan_Analisis_Akademik_22_TI_001_20261214_1545.pdf');
      expect(name.contains('/'), isFalse);
      expect(name.contains(':'), isFalse);
      expect(name.contains('*'), isFalse);
      expect(name.contains('?'), isFalse);
    });

    test('never converts null metrics to zero', () {
      expect(AcademicReportPdfFormatter.formatGpa(null), 'Belum tersedia');
      expect(
        AcademicReportPdfFormatter.formatAttendance(null),
        'Belum tersedia',
      );
      expect(
        AcademicReportPdfFormatter.formatSelfEfficacy(null),
        'Belum tersedia',
      );
      expect(AcademicReportPdfFormatter.formatScore(null), 'Belum tersedia');
    });

    test(
      'maps extended mathematical symbols safely when font lacks glyphs',
      () {
        final safe = AcademicReportPdfFormatter.formatTextForPdf(
          'Defuzzifikasi Z* = ∑(αᵢ·zᵢ) / ∑αᵢ • Kondisi A ∧ B ← R10 ≥ 75%',
        );

        expect(safe, contains('Sigma(alpha_i*z_i)'));
        expect(safe, contains('AND'));
        expect(safe, contains('<-'));
        expect(safe, contains('>= 75%'));
      },
    );
  });

  group('AcademicReportPdfBuilder', () {
    test('loads bundled Apache-2.0 Roboto TTF font assets cleanly', () async {
      final fonts = await fontLoader.load(allowFallback: false);
      expect(fonts.isBundledUnicode, isTrue);
      expect(fonts.supportsRune('A'.runes.first), isTrue);
      expect(fonts.supportsRune('–'.runes.first), isTrue);
      expect(fonts.supportsRune('•'.runes.first), isTrue);
    });

    test('generates complete multi-page A4 PDF with bundled Roboto fonts and matches exact engine values', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final report = await orchestrator.call(
        makeProfile(),
        analyzedAt: fixedAnalyzedAt,
      );

      // 1. Real bundled Roboto TTF output
      final unicodePdf = await builder.buildPdf(
        report,
        knowledgeBase: DefaultKnowledgeBase.simulationDraft,
        generatedAt: fixedGeneratedAt,
      );
      expect(ascii.decode(unicodePdf.sublist(0, 5)), '%PDF-');
      expect(countPdfPages(unicodePdf), greaterThanOrEqualTo(2));

      // 2. Inspectable stream verification via Type1 fallback bundle
      final inspectPdf = await builder.buildPdf(
        report,
        knowledgeBase: DefaultKnowledgeBase.simulationDraft,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final text = extractPdfContentText(inspectPdf);

      expect(text, containsCompact('AKADEMIKU'));
      expect(text, containsCompact('LAPORAN ANALISIS AKADEMIK MAHASISWA'));
      expect(text, containsCompact('Smarter Academic Guidance.'));
      expect(text, containsCompact('Budi Santoso'));
      expect(text, containsCompact('220001'));
      expect(text, containsCompact('Teknik Informatika'));
      expect(text, containsCompact('Analisis lengkap'));
      expect(text, containsCompact('75.00'));
      expect(text, containsCompact('Prioritas Tinggi'));
      expect(text, containsCompact('1. Identitas Mahasiswa'));
      expect(text, containsCompact('2. Ringkasan Analisis Akademik'));
      expect(text, containsCompact('3. Indikator Akademik Utama'));
      expect(text, containsCompact('4. Kondisi & Prioritas Pendampingan'));
      expect(
        text,
        containsCompact('5. Indikasi Permasalahan & Rekomendasi Tindakan'),
      );
      expect(text, containsCompact('6. Penutup & Catatan Etis'));
      expect(text, containsCompact('Indikasi Evaluasi Akademik Prioritas'));
      expect(text, containsCompact('Konsultasi Akademik Terpadu Prioritas'));
      expect(text, containsCompact('bukan diagnosis atau keputusan final'));
      expect(text, containsCompact('Halaman 1 dari'));
      // Jargon teknis internal tidak ditampilkan ke PDF utama Dosen PA
      expect(compact(text).contains(compact('Working Memory')), isFalse);
      expect(compact(text).contains(compact('Defuzzifikasi')), isFalse);
      expect(compact(text).contains(compact('R01')), isFalse);
    });

    test(
      'generates partial PDF when only Fuzzy succeeds (FC notReady)',
      () async {
        final orchestrator = RunAcademicAnalysisUseCase();
        final partialReadiness = const AcademicReadiness(
          fuzzyReadiness: MethodReadiness(
            methodName: 'Fuzzy Tsukamoto',
            isReady: true,
            issues: [],
            completenessStatus: DataCompletenessStatus.complete,
            summaryMessage: 'Data Fuzzy siap.',
          ),
          fcReadiness: MethodReadiness(
            methodName: 'Forward Chaining',
            isReady: false,
            issues: ['Status asesmen masih DRAFT untuk kebutuhan aturan FC.'],
            completenessStatus: DataCompletenessStatus.incompleteAssessment,
            summaryMessage: 'Data Forward Chaining belum siap.',
          ),
          overallStatus: DataCompletenessStatus.incompleteAssessment,
        );
        final profile = makeProfile(
          name: 'Siti Aminah',
          nim: '220002',
          gpa: 3.10,
          attendance: 82.0,
          selfEfficacy: 2.25,
          overrideReadiness: partialReadiness,
        );
        final report = await orchestrator.call(
          profile,
          analyzedAt: fixedAnalyzedAt,
        );

        final pdf = await builder.buildPdf(
          report,
          generatedAt: fixedGeneratedAt,
          fontBundle: PdfFontBundle.helveticaFallback(),
        );
        final text = extractPdfContentText(pdf);

        expect(report.overallStatus, OverallAnalysisStatus.partial);
        expect(text, containsCompact('Siti Aminah'));
        expect(text, containsCompact('Analisis sebagian'));
        expect(text, containsCompact('Skor Prioritas Pendampingan:'));
        expect(
          text,
          containsCompact(
            'Analisis Permasalahan Akademik Belum Dapat Dijalankan',
          ),
        );
      },
    );

    test('generates partial PDF when only Forward Chaining succeeds (Fuzzy notReady)', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final partialReadiness = const AcademicReadiness(
        fuzzyReadiness: MethodReadiness(
          methodName: 'Fuzzy Tsukamoto',
          isReady: false,
          issues: ['Kehadiran belum genap 4 semester (2/4 semester lengkap).'],
          completenessStatus: DataCompletenessStatus.waitingAttendance,
          summaryMessage: 'Data Fuzzy belum siap.',
        ),
        fcReadiness: MethodReadiness(
          methodName: 'Forward Chaining',
          isReady: true,
          issues: [],
          completenessStatus: DataCompletenessStatus.complete,
          summaryMessage: 'Data Forward Chaining siap.',
        ),
        overallStatus: DataCompletenessStatus.waitingAttendance,
      );
      final profile = makeProfile(
        name: 'Rafi Pratama',
        nim: '220003',
        gpa: 2.40,
        attendance: 85.0,
        selfEfficacy: 2.20,
        overrideReadiness: partialReadiness,
      );
      final report = await orchestrator.call(
        profile,
        analyzedAt: fixedAnalyzedAt,
      );

      final pdf = await builder.buildPdf(
        report,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final text = extractPdfContentText(pdf);

      expect(report.overallStatus, OverallAnalysisStatus.partial);
      expect(text, containsCompact('Rafi Pratama'));
      expect(text, containsCompact('Analisis sebagian'));
      expect(text, containsCompact('Data Belum Lengkap'));
      expect(
        text,
        containsCompact('Prioritas Pendampingan Belum Dapat Ditentukan'),
      );
      expect(
        text,
        containsCompact('5. Indikasi Permasalahan & Rekomendasi Tindakan'),
      );
      expect(compact(text).contains(compact('Basis Pengetahuan')), isFalse);
    });

    test(
      'generates partial PDF when Fuzzy fails but FC remains intact',
      () async {
        final orchestrator = RunAcademicAnalysisUseCase(
          evaluateFuzzyUseCase: _ThrowingFuzzyUseCase(),
        );
        final report = await orchestrator.call(
          makeProfile(name: 'Nadia Kusuma', nim: '220004'),
          analyzedAt: fixedAnalyzedAt,
        );

        final pdf = await builder.buildPdf(
          report,
          generatedAt: fixedGeneratedAt,
          fontBundle: PdfFontBundle.helveticaFallback(),
        );
        final text = extractPdfContentText(pdf);

        expect(text, containsCompact('Nadia Kusuma'));
        expect(text, containsCompact('Analisis Prioritas Gagal Diproses'));
        expect(text, containsCompact('Konsultasi Akademik Terpadu Prioritas'));
      },
    );

    test(
      'generates partial PDF when FC fails but Fuzzy remains intact',
      () async {
        final orchestrator = RunAcademicAnalysisUseCase(
          evaluateFcUseCase: _ThrowingFcUseCase(),
        );
        final report = await orchestrator.call(
          makeProfile(name: 'Andi Wijaya', nim: '220005'),
          analyzedAt: fixedAnalyzedAt,
        );

        final pdf = await builder.buildPdf(
          report,
          generatedAt: fixedGeneratedAt,
          fontBundle: PdfFontBundle.helveticaFallback(),
        );
        final text = extractPdfContentText(pdf);

        expect(text, containsCompact('Andi Wijaya'));
        expect(text, containsCompact('75.00'));
        expect(
          text,
          containsCompact('Analisis Permasalahan Akademik Gagal Diproses'),
        );
      },
    );

    test('generates unavailable PDF when both methods are notReady without turning nulls into zeros', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final profile = makeProfile(
        name: 'Dian Pertiwi',
        nim: '220006',
        studyProgram: '-',
        concentration: '',
        cohortYear: 0,
        gpa: null,
        attendance: null,
        attStatus: AttendanceStatus.notStarted,
        completedSemesters: 0,
        selfEfficacy: null,
        assessmentStatus: AssessmentStatus.draft,
        answered: 0,
        totalActive: 16,
      );
      final report = await orchestrator.call(
        profile,
        analyzedAt: fixedAnalyzedAt,
      );

      final pdf = await builder.buildPdf(
        report,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final text = extractPdfContentText(pdf);

      expect(report.overallStatus, OverallAnalysisStatus.unavailable);
      expect(text, containsCompact('Dian Pertiwi'));
      expect(text, containsCompact('Analisis belum tersedia'));
      expect(text, containsCompact('Data Belum Lengkap'));
      expect(text, containsCompact('Belum tersedia'));
      expect(
        compact(text).contains(compact('Skor Prioritas Pendampingan: 0.00')),
        isFalse,
      );
    });

    test('handles Forward Chaining noResult explicitly without claiming problem-free', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final emptyKb = KnowledgeBase(
        version: 'v1.0-empty-rules',
        isSimulationMode: true,
        validationNote: 'Test noResult KB',
        facts: DefaultKnowledgeBase.simulationDraft.facts,
        rules: const [],
        recommendations: DefaultKnowledgeBase.simulationDraft.recommendations,
      );
      final report = await orchestrator.call(
        makeProfile(
          name: 'Dewi Permata',
          nim: '220007',
          gpa: 3.85,
          attendance: 96.0,
          selfEfficacy: 3.80,
        ),
        analyzedAt: fixedAnalyzedAt,
        overrideKnowledgeBase: emptyKb,
      );

      final pdf = await builder.buildPdf(
        report,
        knowledgeBase: emptyKb,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final text = extractPdfContentText(pdf);

      expect(report.fcExecution.isNoResult, isTrue);
      expect(text, containsCompact('Dewi Permata'));
      expect(
        text,
        containsCompact(
          'Belum Ada Indikasi Permasalahan Spesifik yang Terdeteksi',
        ),
      );
      expect(
        text,
        containsCompact(
          'tidak otomatis menyimpulkan mahasiswa bebas dari kendala akademik',
        ),
      );
    });

    test('paginates cleanly across multiple pages with 27 active Fuzzy rules and full Indonesian Unicode without exposing technical clutter', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final baseReport = await orchestrator.call(
        makeProfile(
          name: 'Zahra Al-Faruq — Mahasiswa Uji',
          nim: '220008',
          gpa: 2.30,
          attendance: 65.0,
          selfEfficacy: 2.10,
        ),
        analyzedAt: fixedAnalyzedAt,
      );

      final baseFuzzy = baseReport.fuzzyOutcome!.result!;
      final synthetic27Evaluations = <RuleEvaluation>[
        for (var i = 1; i <= 27; i++)
          RuleEvaluation(
            rule: TsukamotoRule(
              ruleNumber: i,
              gpaLevel: FuzzyLevel.values[(i - 1) % 3],
              attendanceLevel: FuzzyLevel.values[((i - 1) ~/ 3) % 3],
              selfEfficacyLevel: FuzzyLevel.values[((i - 1) ~/ 9) % 3],
              consequent: i.isEven
                  ? OutputConsequent.highPriority
                  : OutputConsequent.lowPriority,
            ),
            gpaDegree: 0.45,
            attendanceDegree: 0.50,
            selfEfficacyDegree: 0.35,
            alphaPredicate: 0.35,
            crispZ: i.isEven ? 75.0 : 25.0,
            weightedContribution: (i.isEven ? 75.0 : 25.0) * 0.35,
          ),
      ];

      final largeFuzzyResult = TsukamotoResult(
        status: baseFuzzy.status,
        input: baseFuzzy.input,
        gpaMembership: baseFuzzy.gpaMembership,
        attendanceMembership: baseFuzzy.attendanceMembership,
        selfEfficacyMembership: baseFuzzy.selfEfficacyMembership,
        ruleEvaluations: synthetic27Evaluations,
        sumAlpha: baseFuzzy.sumAlpha,
        sumAlphaZ: baseFuzzy.sumAlphaZ,
        finalScore: baseFuzzy.finalScore,
        priorityCategory: baseFuzzy.priorityCategory,
        configVersion: baseFuzzy.configVersion,
        isSimulationMode: baseFuzzy.isSimulationMode,
        evaluatedAt: baseFuzzy.evaluatedAt,
      );

      final largeReport = AcademicAnalysisReport(
        student: baseReport.student,
        analyzedAt: baseReport.analyzedAt,
        overallStatus: baseReport.overallStatus,
        readiness: baseReport.readiness,
        fuzzyExecution: MethodExecutionOverview<FuzzyAnalysisOutcome>(
          status: MethodAnalysisStatus.success,
          readiness: baseReport.fuzzyExecution.readiness,
          outcome: FuzzyAnalysisOutcome.success(
            readiness: baseReport.fuzzyExecution.readiness,
            result: largeFuzzyResult,
            guidance: baseReport.fuzzyOutcome!.guidance!,
          ),
        ),
        fcExecution: baseReport.fcExecution,
        summary: baseReport.summary,
      );

      // Bundled Roboto TTF multi-page test
      final unicodeMultiPage = await builder.buildPdf(
        largeReport,
        generatedAt: fixedGeneratedAt,
      );
      expect(countPdfPages(unicodeMultiPage), greaterThanOrEqualTo(2));

      // Stream check with Type1 fallback to inspect page headers & footers
      final inspectMultiPage = await builder.buildPdf(
        largeReport,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final pagesCount = countPdfPages(inspectMultiPage);
      expect(pagesCount, greaterThanOrEqualTo(2));
      final text = extractPdfContentText(inspectMultiPage);
      expect(text, containsCompact('Halaman 1 dari $pagesCount'));
      expect(text, containsCompact('Halaman $pagesCount dari $pagesCount'));
      expect(compact(text).contains(compact('R27')), isFalse);
      expect(text, containsCompact('6. Penutup & Catatan Etis'));
    });

    test('places Identity, Summary, and Academic Indicators on Page 1 and student header on Page 2+ (FASE 6B)', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final report = await orchestrator.call(
        makeProfile(name: 'Budi Santoso', nim: '220001'),
        analyzedAt: fixedAnalyzedAt,
      );

      final inspectPdf = await builder.buildPdf(
        report,
        knowledgeBase: DefaultKnowledgeBase.simulationDraft,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );

      final pageTexts = extractPdfContentText(inspectPdf).trim().split('\n');
      expect(pageTexts.length, greaterThanOrEqualTo(2));

      // Page 1 contains Cover + Bagian 1 + Bagian 2 + Bagian 3 without duplicate running header
      final page1 = compact(pageTexts.first);
      expect(page1, contains(compact('1. Identitas Mahasiswa')));
      expect(page1, contains(compact('2. Ringkasan Analisis Akademik')));
      expect(page1, contains(compact('3. Indikator Akademik Utama')));
      expect(page1, contains(compact('Keterisian Kuesioner')));
      expect(page1, contains(compact('16 / 16 item aktif')));
      expect(page1.contains(compact('Budi Santoso (NIM 220001)')), isFalse);

      // Page 2+ carries student identifier in continuation header + Bagian 5
      final page2 = compact(pageTexts[1]);
      expect(page2, contains(compact('Budi Santoso (NIM 220001)')));
      expect(
        compact(pageTexts.join('\n')),
        contains(compact('5. Indikasi Permasalahan & Rekomendasi Tindakan')),
      );
    });

    test('handles long conclusion and 6 recommendations cleanly across pages without orphan text (FASE 6B)', () async {
      final orchestrator = RunAcademicAnalysisUseCase();
      final base = await orchestrator.call(
        makeProfile(name: 'Zahra Permatasari', nim: '220009'),
        analyzedAt: fixedAnalyzedAt,
      );
      final manyRecs = [
        for (var i = 1; i <= 6; i++)
          FcRecommendationDigest(
            code: 'REC_PANJANG_$i',
            title: 'Rekomendasi Pendampingan Terstruktur Tahap $i',
            category: 'Pendampingan Intensif',
            whyAppears: 'Muncul karena kombinasi indikator akademik membutuhkan pemantauan berkala antara dosen PA dan mahasiswa.',
            advisorSteps: const [
              'Lakukan peninjauan kemajuan belajar mahasiswa secara objektif dan suportif.',
              'Susun target belajar mingguan yang realistis.',
            ],
            triggeredByRuleCodes: const ['R10', 'R11'],
          ),
      ];

      final longReport = AcademicAnalysisReport(
        student: base.student,
        analyzedAt: base.analyzedAt,
        overallStatus: base.overallStatus,
        readiness: base.readiness,
        fuzzyExecution: base.fuzzyExecution,
        fcExecution: base.fcExecution,
        summary: IntegratedReportSummary(
          fuzzyPerspective: base.summary.fuzzyPerspective,
          fcPerspective: ForwardChainingPerspectiveSummary(
            isAvailable: true,
            status: MethodAnalysisStatus.success,
            conditionBullets: base.summary.fcPerspective.conditionBullets,
            derivedIndications: base.summary.fcPerspective.derivedIndications,
            recommendations: manyRecs,
            headline: base.summary.fcPerspective.headline,
            explanation: base.summary.fcPerspective.explanation,
          ),
          overallConclusion:
              '${base.summary.overallConclusion} Pemantauan dilakukan secara berkala.',
          advisorDecisionNote: base.summary.advisorDecisionNote,
        ),
      );

      final unicodePdf = await builder.buildPdf(
        longReport,
        generatedAt: fixedGeneratedAt,
      );
      final pageCount = countPdfPages(unicodePdf);
      expect(pageCount, greaterThanOrEqualTo(3));

      final inspectPdf = await builder.buildPdf(
        longReport,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final text = extractPdfContentText(inspectPdf);
      expect(
        text,
        containsCompact('Rekomendasi Pendampingan Terstruktur Tahap 6'),
      );
      expect(compact(text).contains(compact('REC_PANJANG_6')), isFalse);
      expect(text, containsCompact('Halaman $pageCount dari $pageCount'));
    });

    test('renders Aman & Perlu Diperhatikan statuses, leading-zero NIM, Dosen PA, and data completeness row', () async {
      final orchestrator = RunAcademicAnalysisUseCase();

      // 1. Aman (low priority <= 35) + leading-zero NIM + advisorName
      final amanReport = await orchestrator.call(
        makeProfile(
          id: 's-aman',
          name: 'Nabila Putri',
          nim: '012416001',
          gpa: 3.70,
          attendance: 95.0,
          selfEfficacy: 3.60,
        ),
        analyzedAt: fixedAnalyzedAt,
      );
      final amanPdf = await builder.buildPdf(
        amanReport,
        generatedAt: fixedGeneratedAt,
        advisorName: 'Dr. Budi Hartono, M.Kom.',
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final amanText = extractPdfContentText(amanPdf);
      expect(
        AcademicReportPdfFormatter.buildReportFileName(
          amanReport.student,
          fixedGeneratedAt,
        ),
        'Laporan_Analisis_Akademik_012416001_20261214_1545.pdf',
      );
      expect(amanText, containsCompact('012416001'));
      expect(amanText, containsCompact('Aman'));
      expect(amanText, containsCompact('Dr. Budi Hartono, M.Kom.'));
      expect(amanText, containsCompact('Status Kelengkapan Data'));

      final previewPath = Platform.environment['ADVISIGHT_PDF_PREVIEW_PATH'];
      if (previewPath != null && previewPath.isNotEmpty) {
        final unicodePreview = await builder.buildPdf(
          amanReport,
          generatedAt: fixedGeneratedAt,
          advisorName: 'Dr. Budi Hartono, M.Kom.',
        );
        await File(previewPath).writeAsBytes(unicodePreview, flush: true);
      }

      // 2. Perlu Diperhatikan (>35 - 65) + no advisorName -> omitted in Identity section
      final mediumReport = await orchestrator.call(
        makeProfile(
          id: 's-med',
          name: 'Raka Pratama',
          nim: '012416099',
          gpa: 2.95,
          attendance: 84.0,
          selfEfficacy: 2.85,
        ),
        analyzedAt: fixedAnalyzedAt,
      );
      final medPdf = await builder.buildPdf(
        mediumReport,
        generatedAt: fixedGeneratedAt,
        fontBundle: PdfFontBundle.helveticaFallback(),
      );
      final medText = extractPdfContentText(medPdf);
      expect(medText, containsCompact('012416099'));
      expect(medText, containsCompact('Perlu Diperhatikan'));
      final compactMed = compact(medText);
      final sec1Start = compactMed.indexOf(compact('1. Identitas Mahasiswa'));
      final sec2Start = compactMed.indexOf(
        compact('2. Ringkasan Analisis Akademik'),
      );
      expect(sec1Start, greaterThanOrEqualTo(0));
      expect(sec2Start, greaterThan(sec1Start));
      final section1Only = compactMed.substring(sec1Start, sec2Start);
      expect(section1Only.contains(compact('Dosen PA')), isFalse);
    });
  });
}
