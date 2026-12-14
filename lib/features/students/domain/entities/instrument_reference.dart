/// Read-only reference model for an answer option in the active TIASS instrument.
class InstrumentOptionRef {
  const InstrumentOptionRef({
    required this.label,
    required this.scoreValue,
    required this.order,
  });

  final String label;
  final double scoreValue;
  final int order;
}

/// Read-only reference model for an active question item in the TIASS instrument.
class InstrumentQuestionRef {
  const InstrumentQuestionRef({
    required this.code,
    required this.text,
    this.dimension,
    required this.order,
    required this.isReverseScored,
  });

  final String code;
  final String text;
  final String? dimension;
  final int order;
  final bool isReverseScored;
}

/// Read-only metadata and items of the Self-Assessment instrument from AkademikQ.
class InstrumentReference {
  const InstrumentReference({
    required this.name,
    required this.version,
    this.referenceTitle,
    this.referenceDoi,
    required this.scaleType,
    required this.scaleCount,
    required this.options,
    required this.questions,
  });

  final String name;
  final String version;
  final String? referenceTitle;
  final String? referenceDoi;
  final String scaleType;
  final int scaleCount;
  final List<InstrumentOptionRef> options;
  final List<InstrumentQuestionRef> questions;
}
