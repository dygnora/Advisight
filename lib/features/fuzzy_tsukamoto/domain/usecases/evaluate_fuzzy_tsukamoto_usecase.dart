import '../../../students/domain/entities/student_academic_profile.dart';
import '../config/tsukamoto_config.dart';
import '../engine/tsukamoto_engine.dart';
import '../entities/fuzzy_models.dart';
import '../services/mentoring_guidance_helper.dart';

/// Executes Fuzzy Tsukamoto evaluation for a [StudentAcademicProfile] only when
/// `profile.readiness.fuzzyReadiness` confirms all required inputs are valid.
class EvaluateFuzzyTsukamotoUseCase {
  EvaluateFuzzyTsukamotoUseCase({
    TsukamotoEngine? engine,
    TsukamotoConfig? config,
  }) : _engine = engine ?? const TsukamotoEngine(),
       _config = config ?? TsukamotoConfig.simulationDraft;

  final TsukamotoEngine _engine;
  final TsukamotoConfig _config;

  FuzzyAnalysisOutcome call(
    StudentAcademicProfile profile, {
    TsukamotoConfig? overrideConfig,
    DateTime? evaluatedAt,
  }) {
    final readiness = profile.readiness.fuzzyReadiness;
    if (!readiness.isReady) {
      return FuzzyAnalysisOutcome.incomplete(
        readiness: readiness,
        evaluatedAt: evaluatedAt,
      );
    }

    final gpa = profile.gpa;
    final attendance = profile.attendanceAverage;
    final selfEfficacy = profile.selfEfficacyScore;

    if (gpa == null || attendance == null || selfEfficacy == null) {
      return FuzzyAnalysisOutcome.incomplete(
        readiness: readiness,
        evaluatedAt: evaluatedAt,
      );
    }

    try {
      final result = _engine.evaluate(
        FuzzyInput(
          gpa: gpa,
          attendance: attendance,
          selfEfficacy: selfEfficacy,
        ),
        config: overrideConfig ?? _config,
        evaluatedAt: evaluatedAt,
      );

      if (result.status == TsukamotoStatus.noActiveRules ||
          result.finalScore == null) {
        return FuzzyAnalysisOutcome.noActiveRules(
          readiness: readiness,
          result: result,
        );
      }

      final guidance = MentoringGuidanceHelper.build(
        result,
        dimensionScores: profile.dimensionScores,
        isStudentAudience: false,
      );

      return FuzzyAnalysisOutcome.success(
        readiness: readiness,
        result: result,
        guidance: guidance,
      );
    } catch (e) {
      return FuzzyAnalysisOutcome.error(
        readiness: readiness,
        errorMessage: 'Gagal memproses evaluasi Fuzzy Tsukamoto: $e',
        evaluatedAt: evaluatedAt,
      );
    }
  }
}
