import 'package:intl/intl.dart';

import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../entities/academic_analysis_report.dart';

/// Pure formatting, filename sanitization, and glyph-safe presentation helpers
/// specifically for native PDF generation from [AcademicAnalysisReport].
class AcademicReportPdfFormatter {
  const AcademicReportPdfFormatter._();

  static final RegExp _invalidFileChars = RegExp(r'[^A-Za-z0-9._-]+');
  static final RegExp _multiUnderscore = RegExp(r'_+');

  /// Produces a safe, descriptive PDF filename in the form:
  /// `Laporan_Analisis_Akademik_<NIM>_<YYYYMMDD_HHmm>.pdf`
  static String buildReportFileName(
    StudentAnalysisReference student,
    DateTime generatedAt,
  ) {
    final safeNim = sanitizeFileNameSegment(
      student.nim,
      fallback: sanitizeFileNameSegment(
        student.respondentCode,
        fallback: 'MAHASISWA',
      ),
    );
    final stamp = DateFormat('yyyyMMdd_HHmm').format(generatedAt.toLocal());
    return 'Laporan_Analisis_Akademik_${safeNim}_$stamp.pdf';
  }

  /// Removes unsafe filesystem characters so generated filenames are portable
  /// across Android, iOS, desktop, and web.
  static String sanitizeFileNameSegment(
    String raw, {
    String fallback = 'TIDAK_DIKETAHUI',
  }) {
    final cleaned = raw
        .trim()
        .replaceAll(_invalidFileChars, '_')
        .replaceAll(_multiUnderscore, '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  /// Maps unsupported Unicode math/punctuation runes only when [isRuneSupported]
  /// reports that the active PDF font lacks a glyph, ensuring Indonesian prose
  /// remains natural while eliminating missing-glyph boxes.
  static String formatTextForPdf(
    String text, {
    bool Function(int rune)? isRuneSupported,
  }) {
    if (text.isEmpty) return text;
    if (isRuneSupported == null) {
      return _normalizeExtendedSymbols(text);
    }

    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x0A || rune == 0x0D || rune == 0x09) {
        buffer.writeCharCode(rune);
        continue;
      }
      if (isRuneSupported(rune)) {
        buffer.writeCharCode(rune);
      } else {
        buffer.write(_fallbackForRune(rune));
      }
    }
    return buffer.toString();
  }

  static String _normalizeExtendedSymbols(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      buffer.write(_fallbackForRune(rune));
    }
    return buffer.toString();
  }

  static String _fallbackForRune(int rune) {
    return switch (rune) {
      0x2013 || 0x2014 => '-', // en dash, em dash
      0x2018 || 0x2019 => "'", // curly single quotes
      0x201C || 0x201D => '"', // curly double quotes
      0x2022 => '-', // bullet
      0x00B7 => '*', // middle dot
      0x2265 => '>=',
      0x2264 => '<=',
      0x2211 => 'Sigma', // ∑
      0x03B1 => 'alpha', // α
      0x03BC => 'mu', // μ
      0x1D62 => '_i', // subscript i
      0x2227 => 'AND', // ∧
      0x2190 => '<-', // ←
      0x2192 => '->', // →
      0x00E9 || 0x00E8 || 0x00EA || 0x00EB => 'e',
      0x00C9 || 0x00C8 || 0x00CA || 0x00CB => 'E',
      _ => (rune >= 0x20 && rune <= 0x7E) ? String.fromCharCode(rune) : '?',
    };
  }

  static String overallStatusBadgeLabel(OverallAnalysisStatus status) {
    return switch (status) {
      OverallAnalysisStatus.complete => 'Analisis lengkap',
      OverallAnalysisStatus.partial => 'Analisis sebagian',
      OverallAnalysisStatus.unavailable => 'Analisis belum tersedia',
    };
  }

  static String methodStatusLabel(MethodAnalysisStatus status) => status.label;

  static String priorityLabel(PriorityCategory? category) {
    return category?.label ?? 'Belum tersedia';
  }

  static String formatGpa(double? value) {
    if (value == null) return 'Belum tersedia';
    return value.toStringAsFixed(2);
  }

  static String formatAttendance(double? value) {
    if (value == null) return 'Belum tersedia';
    return '${value.toStringAsFixed(1)}%';
  }

  static String formatSelfEfficacy(double? value) {
    if (value == null) return 'Belum tersedia';
    return value.toStringAsFixed(2);
  }

  static String formatScore(double? value) {
    if (value == null) return 'Belum tersedia';
    return value.toStringAsFixed(2);
  }

  static String formatMembership(double value) => value.toStringAsFixed(4);

  static String formatCrispZ(double value) => value.toStringAsFixed(2);

  static String formatDateTime(DateTime dt) {
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  static bool hasMeaningfulValue(String? raw) {
    if (raw == null) return false;
    final trimmed = raw.trim();
    return trimmed.isNotEmpty && trimmed != '-';
  }

  static String? optionalField(String? raw) {
    return hasMeaningfulValue(raw) ? raw!.trim() : null;
  }
}
