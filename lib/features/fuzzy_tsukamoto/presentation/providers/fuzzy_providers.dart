import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../students/domain/entities/student_academic_profile.dart';
import '../../domain/config/tsukamoto_config.dart';
import '../../domain/engine/tsukamoto_defuzzifier.dart';
import '../../domain/engine/tsukamoto_engine.dart';
import '../../domain/entities/fuzzy_models.dart';
import '../../domain/usecases/evaluate_fuzzy_tsukamoto_usecase.dart';

final tsukamotoConfigProvider = Provider<TsukamotoConfig>((ref) {
  return TsukamotoConfig.simulationDraft;
});

final tsukamotoDefuzzifierProvider = Provider<TsukamotoDefuzzifier>((ref) {
  return const TsukamotoDefuzzifier();
});

final tsukamotoEngineProvider = Provider<TsukamotoEngine>((ref) {
  return TsukamotoEngine(defuzzifier: ref.watch(tsukamotoDefuzzifierProvider));
});

final evaluateFuzzyTsukamotoUseCaseProvider =
    Provider<EvaluateFuzzyTsukamotoUseCase>((ref) {
      return EvaluateFuzzyTsukamotoUseCase(
        engine: ref.watch(tsukamotoEngineProvider),
        config: ref.watch(tsukamotoConfigProvider),
      );
    });

final fuzzyAnalysisForStudentProvider =
    Provider.family<FuzzyAnalysisOutcome, StudentAcademicProfile>((
      ref,
      profile,
    ) {
      return ref.watch(evaluateFuzzyTsukamotoUseCaseProvider).call(profile);
    });
