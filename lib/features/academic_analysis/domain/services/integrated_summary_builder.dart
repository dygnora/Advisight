import '../../../forward_chaining/domain/config/default_knowledge_base.dart';
import '../../../forward_chaining/domain/entities/fc_models.dart';
import '../../../forward_chaining/domain/services/recommendation_presentation_helper.dart';
import '../../../fuzzy_tsukamoto/domain/entities/fuzzy_models.dart';
import '../entities/academic_analysis_report.dart';

/// Builds a strictly partitioned [IntegratedReportSummary] from independent
/// Fuzzy Tsukamoto and Forward Chaining execution outcomes without cross-feeding
/// outputs between engines.
class IntegratedSummaryBuilder {
  const IntegratedSummaryBuilder({
    this.knowledgeBase = DefaultKnowledgeBase.simulationDraft,
  });

  final KnowledgeBase knowledgeBase;

  static const String defaultAdvisorDecisionNote =
      'Hasil sistem merupakan indikasi dan rekomendasi pendukung keputusan '
      'berbasis data akademik yang tersedia. Keputusan akhir pendampingan '
      'tetap berada pada pertimbangan Dosen PA.';

  IntegratedReportSummary build({
    required MethodExecutionOverview<FuzzyAnalysisOutcome> fuzzyExecution,
    required MethodExecutionOverview<FcAnalysisOutcome> fcExecution,
    KnowledgeBase? overrideKnowledgeBase,
  }) {
    final kb = overrideKnowledgeBase ?? knowledgeBase;
    final fuzzyPerspective = _buildFuzzyPerspective(fuzzyExecution);
    final fcPerspective = _buildFcPerspective(fcExecution, kb);
    final overallConclusion = _buildOverallConclusion(
      fuzzyPerspective: fuzzyPerspective,
      fcPerspective: fcPerspective,
      fuzzyExecution: fuzzyExecution,
      fcExecution: fcExecution,
    );

    return IntegratedReportSummary(
      fuzzyPerspective: fuzzyPerspective,
      fcPerspective: fcPerspective,
      overallConclusion: overallConclusion,
      advisorDecisionNote: defaultAdvisorDecisionNote,
    );
  }

  FuzzyPerspectiveSummary _buildFuzzyPerspective(
    MethodExecutionOverview<FuzzyAnalysisOutcome> execution,
  ) {
    final outcome = execution.outcome;
    if (execution.status == MethodAnalysisStatus.success &&
        outcome != null &&
        outcome.result != null) {
      final result = outcome.result!;
      final guidance = outcome.guidance;
      final scoreText = result.finalScore != null
          ? result.finalScore!.toStringAsFixed(2)
          : '-';
      final categoryLabel =
          result.priorityCategory?.label ?? 'Tidak Terdefinisi';

      return FuzzyPerspectiveSummary(
        isAvailable: true,
        status: MethodAnalysisStatus.success,
        finalScore: result.finalScore,
        priorityCategory: result.priorityCategory,
        subBandLabel: guidance?.subBandLabel,
        urgencyFrame: guidance?.urgencyFrame,
        headline:
            'Prioritas Pendampingan $categoryLabel (Skor Fuzzy $scoreText)',
        explanation:
            guidance?.interpretation ??
            'Evaluasi Fuzzy Tsukamoto menghasilkan skor $scoreText dengan kategori prioritas $categoryLabel.',
      );
    }

    if (execution.status == MethodAnalysisStatus.notReady) {
      final issues = execution.readiness.issues;
      final issueDetail = issues.isNotEmpty
          ? ' Kekurangan: ${issues.join(" ")}'
          : '';
      return FuzzyPerspectiveSummary(
        isAvailable: false,
        status: MethodAnalysisStatus.notReady,
        headline: 'Prioritas Fuzzy Tsukamoto Belum Tersedia',
        explanation: '${execution.readiness.summaryMessage}$issueDetail',
      );
    }

    if (execution.status == MethodAnalysisStatus.noResult) {
      return FuzzyPerspectiveSummary(
        isAvailable: false,
        status: MethodAnalysisStatus.noResult,
        headline: 'Tidak Ada Aturan Fuzzy yang Aktif',
        explanation: execution.errorMessage ?? 'Data lengkap, namun tidak ada aturan Fuzzy Tsukamoto yang aktif untuk kombinasi input saat ini.',
      );
    }

    return FuzzyPerspectiveSummary(
      isAvailable: false,
      status: MethodAnalysisStatus.failed,
      headline: 'Evaluasi Fuzzy Tsukamoto Gagal Diproses',
      explanation:
          execution.errorMessage ??
          'Terjadi kendala teknis saat menjalankan evaluasi Fuzzy Tsukamoto.',
    );
  }

  ForwardChainingPerspectiveSummary _buildFcPerspective(
    MethodExecutionOverview<FcAnalysisOutcome> execution,
    KnowledgeBase kb,
  ) {
    final outcome = execution.outcome;
    if (execution.status == MethodAnalysisStatus.success &&
        outcome != null &&
        outcome.result != null) {
      final result = outcome.result!;
      final derivedIndications = _extractDerivedIndications(result, kb);
      final digests = <FcRecommendationDigest>[];

      for (final resolved in result.recommendations) {
        final guidance =
            outcome.recommendationGuidances[resolved.recommendation.code] ??
            RecommendationPresentationHelper.guidanceFor(resolved);
        digests.add(
          FcRecommendationDigest(
            code: resolved.recommendation.code,
            title: resolved.recommendation.title,
            category: resolved.recommendation.category,
            whyAppears: guidance.whyAppears,
            advisorSteps: List.unmodifiable(guidance.advisorSteps),
            triggeredByRuleCodes: List.unmodifiable(
              resolved.triggeredByRuleCodes,
            ),
          ),
        );
      }

      final recCount = digests.length;
      final indCount = derivedIndications.length;
      return ForwardChainingPerspectiveSummary(
        isAvailable: true,
        status: MethodAnalysisStatus.success,
        conditionBullets: List.unmodifiable(outcome.conditionBullets),
        derivedIndications: List.unmodifiable(derivedIndications),
        recommendations: List.unmodifiable(digests),
        headline:
            'Teridentifikasi $indCount Indikasi Kondisi & $recCount Rekomendasi Pendampingan',
        explanation: outcome.conditionSummary ?? 'Forward Chaining mengidentifikasi indikasi kondisi akademik sebagai dasar rekomendasi pendampingan.',
      );
    }

    if (execution.status == MethodAnalysisStatus.notReady) {
      final issues = execution.readiness.issues;
      final issueDetail = issues.isNotEmpty
          ? ' Kekurangan: ${issues.join(" ")}'
          : '';
      return ForwardChainingPerspectiveSummary(
        isAvailable: false,
        status: MethodAnalysisStatus.notReady,
        headline: 'Analisis Forward Chaining Belum Tersedia',
        explanation: '${execution.readiness.summaryMessage}$issueDetail',
      );
    }

    if (execution.status == MethodAnalysisStatus.noResult) {
      return ForwardChainingPerspectiveSummary(
        isAvailable: false,
        status: MethodAnalysisStatus.noResult,
        conditionBullets: outcome != null
            ? List.unmodifiable(outcome.conditionBullets)
            : const [],
        headline: 'Belum Ada Aturan Forward Chaining yang Terpenuhi',
        explanation:
            'Data akademik lengkap, namun tidak ada aturan rekomendasi pada basis pengetahuan ${outcome?.result?.kbVersion ?? kb.version} yang cocok untuk menghasilkan rekomendasi. Ketiadaan rekomendasi ini tidak menyimpulkan mahasiswa berada dalam kondisi baik; disarankan konfirmasi langsung oleh Dosen PA.',
      );
    }

    return ForwardChainingPerspectiveSummary(
      isAvailable: false,
      status: MethodAnalysisStatus.failed,
      headline: 'Evaluasi Forward Chaining Gagal Diproses',
      explanation:
          execution.errorMessage ??
          'Terjadi kendala teknis saat menjalankan evaluasi Forward Chaining.',
    );
  }

  List<String> _extractDerivedIndications(
    ForwardChainingResult result,
    KnowledgeBase kb,
  ) {
    final indications = <String>[];
    for (final factCode in result.derivedFacts) {
      final fact = kb.findFact(factCode);
      if (fact == null) {
        if (!factCode.startsWith('GOAL_')) {
          indications.add('Indikasi terdeteksi: $factCode');
        }
        continue;
      }
      if (fact.type == FactType.derived) {
        indications.add('${fact.name}: ${fact.description}');
      }
    }
    return indications;
  }

  String _buildOverallConclusion({
    required FuzzyPerspectiveSummary fuzzyPerspective,
    required ForwardChainingPerspectiveSummary fcPerspective,
    required MethodExecutionOverview<FuzzyAnalysisOutcome> fuzzyExecution,
    required MethodExecutionOverview<FcAnalysisOutcome> fcExecution,
  }) {
    final segments = <String>[];

    // Fuzzy segment
    if (fuzzyPerspective.isAvailable) {
      final scoreText = fuzzyPerspective.finalScore != null
          ? fuzzyPerspective.finalScore!.toStringAsFixed(2)
          : '-';
      final category = fuzzyPerspective.priorityCategory?.label ?? '-';
      segments.add(
        'Berdasarkan Fuzzy Tsukamoto, prioritas pendampingan berada pada kategori $category (skor $scoreText).',
      );
    } else if (fuzzyExecution.isNotReady) {
      segments.add(
        'Analisis prioritas Fuzzy Tsukamoto belum tersedia karena data persyaratan belum lengkap.',
      );
    } else if (fuzzyExecution.isNoResult) {
      segments.add(
        'Analisis Fuzzy Tsukamoto belum menghasilkan skor prioritas karena tidak ada aturan fuzzy yang aktif.',
      );
    } else {
      segments.add(
        'Analisis prioritas Fuzzy Tsukamoto gagal diproses karena kendala teknis.',
      );
    }

    // Forward Chaining segment
    if (fcPerspective.isAvailable) {
      final recTitles = fcPerspective.recommendations
          .map((r) => r.title)
          .join(', ');
      segments.add(
        'Secara independen, Forward Chaining mengidentifikasi ${fcPerspective.derivedIndications.length} indikasi kondisi akademik dengan ${fcPerspective.recommendations.length} rekomendasi tindakan PA ($recTitles).',
      );
    } else if (fcExecution.isNotReady) {
      segments.add(
        'Analisis Forward Chaining belum tersedia karena data persyaratan belum lengkap.',
      );
    } else if (fcExecution.isNoResult) {
      segments.add(
        'Analisis Forward Chaining tidak menghasilkan rekomendasi yang cocok pada aturan saat ini, sehingga tidak dapat disimpulkan bahwa mahasiswa berada dalam kondisi baik tanpa konfirmasi Dosen PA.',
      );
    } else {
      segments.add(
        'Analisis Forward Chaining gagal diproses karena kendala teknis.',
      );
    }

    if (!fuzzyPerspective.isAvailable && !fcPerspective.isAvailable) {
      segments.add(
        'Saat ini belum ada hasil inferensi yang valid dari kedua metode untuk dijadikan dasar laporan otomatis.',
      );
    } else if (!fuzzyPerspective.isAvailable || !fcPerspective.isAvailable) {
      segments.add(
        'Laporan menyajikan hasil dari metode yang tersedia secara parsial sementara metode lainnya masih menunggu kelengkapan data atau pemulihan proses.',
      );
    } else {
      segments.add(
        'Kedua hasil bersifat saling melengkapi untuk membantu Dosen PA menentukan fokus dan prioritas pendampingan.',
      );
    }

    return segments.join(' ');
  }
}
