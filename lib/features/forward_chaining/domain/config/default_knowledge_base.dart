import '../entities/fc_models.dart';
import 'fc_fact_catalog.dart';
import 'fc_recommendation_catalog.dart';
import 'fc_rule_catalog.dart';

/// Assembles the active `v1.0` Knowledge Base (`simulationDraft`) matching
/// AkademikFC (`R01`–`R16` only; no consultation-dependent `R17`–`R21`).
class DefaultKnowledgeBase {
  const DefaultKnowledgeBase._();

  static const KnowledgeBase simulationDraft = KnowledgeBase(
    version: 'v1.0',
    isSimulationMode: false,
    validationNote: 'Basis pengetahuan Forward Chaining aktif untuk rekomendasi pendampingan akademik.',
    facts: FcFactCatalog.v1Facts,
    rules: FcRuleCatalog.v1Rules,
    recommendations: FcRecommendationCatalog.v1Recommendations,
  );
}
