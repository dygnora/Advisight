/// Explicit data completeness classification for Academic Advisor review.
enum DataCompletenessStatus {
  complete('Data Lengkap'),
  waitingAttendance('Menunggu Data Absensi'),
  incompleteAssessment('Self Assessment Belum Lengkap'),
  missingGpa('Data IPK Tidak Tersedia'),
  incompleteMultiple('Data Belum Lengkap');

  const DataCompletenessStatus(this.label);
  final String label;
}

/// Independent readiness status for a single inference method (Fuzzy or FC).
class MethodReadiness {
  const MethodReadiness({
    required this.methodName,
    required this.isReady,
    required this.issues,
    required this.completenessStatus,
    required this.summaryMessage,
  });

  final String methodName;
  final bool isReady;
  final List<String> issues;
  final DataCompletenessStatus completenessStatus;
  final String summaryMessage;
}

/// Combined (yet independently evaluated) readiness state for both Advisight engines.
class AcademicReadiness {
  const AcademicReadiness({
    required this.fuzzyReadiness,
    required this.fcReadiness,
    required this.overallStatus,
  });

  final MethodReadiness fuzzyReadiness;
  final MethodReadiness fcReadiness;
  final DataCompletenessStatus overallStatus;

  bool get isBothReady => fuzzyReadiness.isReady && fcReadiness.isReady;
  bool get isAnyReady => fuzzyReadiness.isReady || fcReadiness.isReady;
  bool get isPartialReady => fuzzyReadiness.isReady != fcReadiness.isReady;

  String get overallLabel {
    if (isBothReady) return 'Data Lengkap';
    if (isPartialReady) return 'Siap Sebagian';
    return overallStatus.label;
  }
}
