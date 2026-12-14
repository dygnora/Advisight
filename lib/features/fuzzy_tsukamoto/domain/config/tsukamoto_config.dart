import '../entities/fuzzy_models.dart';
import '../functions/membership_function.dart';
import 'tsukamoto_rule_base.dart';

/// Membership function triple (Low, Medium, High) for one input variable.
class VariableFuzzySets {
  const VariableFuzzySets({
    required this.variableName,
    required this.domainLabel,
    required this.low,
    required this.medium,
    required this.high,
  });

  final String variableName;
  final String domainLabel;
  final MembershipFunction low;
  final MembershipFunction medium;
  final MembershipFunction high;

  VariableMembership fuzzify(double x) {
    return VariableMembership(
      low: low.evaluate(x),
      medium: medium.evaluate(x),
      high: high.evaluate(x),
    );
  }
}

/// Centralized, versioned configuration for the Fuzzy Tsukamoto model.
///
/// All boundaries, monotonic consequents, thresholds, and 27 rules are ported
/// verbatim from AkademikFT (`TsukamotoConfig.simulationDraft`) to guarantee
/// exact mathematical parity.
class TsukamotoConfig {
  const TsukamotoConfig({
    required this.configVersion,
    required this.isSimulationMode,
    required this.validationNote,
    required this.gpaSets,
    required this.attendanceSets,
    required this.selfEfficacySets,
    required this.lowPriorityConsequent,
    required this.highPriorityConsequent,
    required this.rules,
    this.outputThresholds,
  });

  final String configVersion;
  final bool isSimulationMode;
  final String validationNote;
  final VariableFuzzySets gpaSets;
  final VariableFuzzySets attendanceSets;
  final VariableFuzzySets selfEfficacySets;
  final MonotonicConsequentMF lowPriorityConsequent;
  final MonotonicConsequentMF highPriorityConsequent;
  final List<TsukamotoRule> rules;
  final OutputThresholds? outputThresholds;

  MonotonicConsequentMF consequentFor(OutputConsequent consequent) {
    return switch (consequent) {
      OutputConsequent.lowPriority => lowPriorityConsequent,
      OutputConsequent.highPriority => highPriorityConsequent,
    };
  }

  /// Active Fuzzy Tsukamoto configuration ported identically from AkademikFT.
  static final TsukamotoConfig simulationDraft = TsukamotoConfig(
    configVersion: 'v1.0',
    isSimulationMode: false,
    validationNote: 'Konfigurasi model Fuzzy Tsukamoto aktif untuk penentuan prioritas pendampingan akademik.',
    // Overlap 10% dari rentang skala pada tiap variabel:
    // - IPK (0.00–4.00): 10% = 0.40 (overlap di 2.35–2.75 dan 3.10–3.50)
    // - Kehadiran (0–100%): 10% = 10.0 (overlap di 65–75 dan 80–90)
    // - Self-Efficacy (1.00–4.00, rentang 3.00): 10% = 0.30 (overlap di 2.20–2.50 dan 2.95–3.25)
    gpaSets: const VariableFuzzySets(
      variableName: 'IPK',
      domainLabel: '0.00 – 4.00',
      low: LeftShoulderMF(flatEnd: 2.00, zeroStart: 2.75),
      medium: TriangularMF(left: 2.35, peak: 2.95, right: 3.50),
      high: RightShoulderMF(zeroEnd: 3.10, flatStart: 3.60),
    ),
    attendanceSets: const VariableFuzzySets(
      variableName: 'Kehadiran',
      domainLabel: '0 – 100%',
      low: LeftShoulderMF(flatEnd: 55.0, zeroStart: 75.0),
      medium: TriangularMF(left: 65.0, peak: 77.5, right: 90.0),
      high: RightShoulderMF(zeroEnd: 80.0, flatStart: 95.0),
    ),
    selfEfficacySets: const VariableFuzzySets(
      variableName: 'Academic Self-Efficacy',
      domainLabel: '1.00 – 4.00',
      low: LeftShoulderMF(flatEnd: 1.75, zeroStart: 2.50),
      medium: TriangularMF(left: 2.20, peak: 2.75, right: 3.25),
      high: RightShoulderMF(zeroEnd: 2.95, flatStart: 3.40),
    ),
    lowPriorityConsequent: const MonotonicDecreasingMF(
      minDomain: 0.0,
      maxDomain: 50.0,
    ),
    highPriorityConsequent: const MonotonicIncreasingMF(
      minDomain: 50.0,
      maxDomain: 100.0,
    ),
    outputThresholds: const OutputThresholds(
      lowMaxInclusive: 35.0,
      mediumMaxInclusive: 65.0,
    ),
    rules: TsukamotoRuleBase.buildDefault27Rules(),
  );
}
