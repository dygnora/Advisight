import '../../../../core/errors/error_mapper.dart';
import '../../../auth/domain/entities/advisor_profile.dart';
import '../../domain/entities/instrument_reference.dart';
import '../../domain/entities/student_academic_profile.dart';
import '../../domain/policies/student_access_policy.dart';
import '../../domain/repositories/student_academic_repository.dart';
import '../../domain/usecases/validate_academic_readiness_usecase.dart';
import '../datasources/self_efficacy_calculator.dart';
import '../datasources/student_academic_remote_datasource.dart';
import '../models/student_academic_model.dart';

/// Repository combining AkademikQ read-only data, Self-Efficacy calculation
/// (1.00–4.00), independent readiness validation, and [StudentAccessPolicy].
class StudentAcademicRepositoryImpl implements StudentAcademicRepository {
  StudentAcademicRepositoryImpl({
    required this._remoteDataSource,
    required this._accessPolicy,
    ValidateAcademicReadinessUseCase? readinessValidator,
  }) : _readinessValidator =
           readinessValidator ?? const ValidateAcademicReadinessUseCase();

  final StudentAcademicRemoteDataSource _remoteDataSource;
  final StudentAccessPolicy _accessPolicy;
  final ValidateAcademicReadinessUseCase _readinessValidator;

  @override
  Future<StudentAccessEvaluation<StudentAcademicProfile>>
  fetchAcademicProfiles({required AdvisorProfile advisor}) async {
    try {
      // Fail-closed before performing any remote data read in production mode.
      _accessPolicy.ensureAuthorized(advisor);

      final bundle = await _remoteDataSource.fetchAcademicRawBundle();

      final programNameById = <String, String>{};
      for (final p in bundle.studyProgramRows) {
        final id = p['id'];
        final name = p['name'];
        if (id is String && name is String) {
          programNameById[id] = name;
        }
      }

      final concNameById = <String, String>{};
      for (final c in bundle.concentrationRows) {
        final id = c['id'];
        final name = c['name'];
        if (id is String && name is String) {
          concNameById[id] = name;
        }
      }

      final questionsByInstrument =
          SelfEfficacyCalculator.groupActiveQuestionsByInstrument(
            bundle.questionRows,
          );

      final optionsByInstrument = <String, List<Map<String, dynamic>>>{};
      for (final o in bundle.answerOptionRows) {
        final instId = o['instrument_id'];
        if (instId is String && instId.isNotEmpty) {
          optionsByInstrument.putIfAbsent(instId, () => []).add(o);
        }
      }

      final answersBySubmission = <String, List<Map<String, dynamic>>>{};
      for (final a in bundle.assessmentAnswerRows) {
        final subId = a['submission_id'];
        if (subId is String && subId.isNotEmpty) {
          answersBySubmission.putIfAbsent(subId, () => []).add(a);
        }
      }

      final profiles = <StudentAcademicProfile>[];
      final seenRespondentIds = <String>{};
      for (final row in bundle.summaryRows) {
        final respondentId = row['respondent_id'] as String?;
        if (respondentId == null ||
            respondentId.isEmpty ||
            !seenRespondentIds.add(respondentId)) {
          continue;
        }
        final studyProgramId = row['study_program_id'] as String? ?? '';
        final concentrationId = row['concentration_id'] as String? ?? '';
        final instrumentId = row['instrument_id'] as String?;
        final submissionId = row['assessment_submission_id'] as String?;

        final activeQuestions = instrumentId != null
            ? (questionsByInstrument[instrumentId] ?? const [])
            : const <Map<String, dynamic>>[];
        final options = instrumentId != null
            ? (optionsByInstrument[instrumentId] ?? const [])
            : const <Map<String, dynamic>>[];
        final answers = submissionId != null
            ? (answersBySubmission[submissionId] ?? const [])
            : const <Map<String, dynamic>>[];

        final efficacyCalc = SelfEfficacyCalculator.compute(
          activeQuestions: activeQuestions,
          answerOptions: options,
          answers: answers,
        );

        profiles.add(
          StudentAcademicModel.fromRow(
            row: row,
            studyProgramName: programNameById[studyProgramId] ?? '-',
            concentrationName: concNameById[concentrationId] ?? '-',
            efficacyComputation: efficacyCalc,
            readinessValidator: _readinessValidator,
          ),
        );
      }

      profiles.sort(
        (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      );

      return await _accessPolicy.apply<StudentAcademicProfile>(
        advisor: advisor,
        records: profiles,
        respondentIdSelector: (p) => p.respondentId,
      );
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async {
    try {
      return await _remoteDataSource.fetchActiveInstrumentReference();
    } catch (e) {
      throw ErrorMapper.map(e);
    }
  }
}
