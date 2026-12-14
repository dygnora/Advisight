import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Holds the four font weights used across native Advisight PDF documents.
class PdfFontBundle {
  const PdfFontBundle({
    required this.regular,
    required this.bold,
    required this.italic,
    required this.boldItalic,
    required this.isBundledUnicode,
    this.supportedRunes,
  });

  factory PdfFontBundle.helveticaFallback() {
    return PdfFontBundle(
      regular: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
      isBundledUnicode: false,
    );
  }

  final pw.Font regular;
  final pw.Font bold;
  final pw.Font italic;
  final pw.Font boldItalic;
  final bool isBundledUnicode;
  final Set<int>? supportedRunes;

  pw.ThemeData toThemeData() {
    return pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      italic: italic,
      boldItalic: boldItalic,
    );
  }

  bool supportsRune(int rune) {
    final runes = supportedRunes;
    if (runes != null) return runes.contains(rune);
    return rune >= 0x20 && rune <= 0x7E;
  }
}

/// Loads bundled Apache-2.0 Roboto TTF fonts from Flutter assets so generated
/// PDFs never depend on developer workstation fonts and cleanly support
/// Indonesian prose across Android, iOS, desktop, and web.
class PdfFontLoader {
  PdfFontLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  static const String regularAssetPath = 'assets/fonts/Roboto-Regular.ttf';
  static const String boldAssetPath = 'assets/fonts/Roboto-Bold.ttf';
  static const String italicAssetPath = 'assets/fonts/Roboto-Italic.ttf';
  static const String boldItalicAssetPath =
      'assets/fonts/Roboto-BoldItalic.ttf';

  final AssetBundle _bundle;
  PdfFontBundle? _cached;

  Future<PdfFontBundle> load({bool allowFallback = true}) async {
    if (_cached != null) return _cached!;

    try {
      final reg = _toOwnedByteData(await _bundle.load(regularAssetPath));
      final bold = _toOwnedByteData(await _bundle.load(boldAssetPath));
      final italic = _toOwnedByteData(await _bundle.load(italicAssetPath));
      final boldItalic = _toOwnedByteData(
        await _bundle.load(boldItalicAssetPath),
      );

      final regularParser = TtfParser(reg);
      final boldParser = TtfParser(bold);
      final supportedRunes = regularParser.charToGlyphIndexMap.keys
          .where(boldParser.charToGlyphIndexMap.containsKey)
          .toSet();

      final bundle = PdfFontBundle(
        regular: pw.Font.ttf(reg),
        bold: pw.Font.ttf(bold),
        italic: pw.Font.ttf(italic),
        boldItalic: pw.Font.ttf(boldItalic),
        isBundledUnicode: true,
        supportedRunes: supportedRunes,
      );
      _cached = bundle;
      return bundle;
    } catch (_) {
      if (!allowFallback) rethrow;
      return PdfFontBundle.helveticaFallback();
    }
  }

  static ByteData _toOwnedByteData(ByteData data) {
    if (data.offsetInBytes == 0 &&
        data.lengthInBytes == data.buffer.lengthInBytes) {
      return data;
    }
    return Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    ).buffer.asByteData();
  }
}
