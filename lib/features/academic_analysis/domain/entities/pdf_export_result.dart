/// Platform mechanism used to deliver a generated PDF report to the PA.
enum PdfDeliveryChannel { shareSheet }

/// Outcome returned by the platform delivery channel.
enum PdfDeliveryOutcome { shared, dismissed }

/// Metadata describing a completed PDF export invocation without leaking
/// personal student data or storage-path assumptions.
class PdfExportResult {
  const PdfExportResult({
    required this.fileName,
    required this.byteLength,
    required this.channel,
    required this.outcome,
    required this.generatedAt,
  });

  final String fileName;
  final int byteLength;
  final PdfDeliveryChannel channel;
  final PdfDeliveryOutcome outcome;
  final DateTime generatedAt;
}
