import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/instrument_reference.dart';

/// Raw read-only snapshot bundle fetched from AkademikQ's Supabase tables/view.
class AcademicRawBundle {
  const AcademicRawBundle({
    required this.summaryRows,
    required this.studyProgramRows,
    required this.concentrationRows,
    required this.questionRows,
    required this.answerOptionRows,
    required this.assessmentAnswerRows,
  });

  final List<Map<String, dynamic>> summaryRows;
  final List<Map<String, dynamic>> studyProgramRows;
  final List<Map<String, dynamic>> concentrationRows;
  final List<Map<String, dynamic>> questionRows;
  final List<Map<String, dynamic>> answerOptionRows;
  final List<Map<String, dynamic>> assessmentAnswerRows;
}

/// Remote read-only datasource interface for AkademikQ data.
abstract class StudentAcademicRemoteDataSource {
  Future<AcademicRawBundle> fetchAcademicRawBundle();
  Future<InstrumentReference?> fetchActiveInstrumentReference();
}

/// Read-only Supabase implementation querying shared AkademikQ tables & view.
class SupabaseStudentAcademicRemoteDataSource
    implements StudentAcademicRemoteDataSource {
  SupabaseStudentAcademicRemoteDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<AcademicRawBundle> fetchAcademicRawBundle() async {
    final results = await Future.wait([
      _client.from('v_respondent_research_data').select(),
      _client.from('study_programs').select('id, name'),
      _client.from('concentrations').select('id, name'),
      _client
          .from('questions')
          .select('id, instrument_id, dimension, is_reverse_scored, is_active'),
      _client.from('answer_options').select('id, instrument_id, score_value'),
      _client
          .from('assessment_answers')
          .select('submission_id, question_id, answer_option_id'),
    ]);

    return AcademicRawBundle(
      summaryRows: List<Map<String, dynamic>>.from(results[0]),
      studyProgramRows: List<Map<String, dynamic>>.from(results[1]),
      concentrationRows: List<Map<String, dynamic>>.from(results[2]),
      questionRows: List<Map<String, dynamic>>.from(results[3]),
      answerOptionRows: List<Map<String, dynamic>>.from(results[4]),
      assessmentAnswerRows: List<Map<String, dynamic>>.from(results[5]),
    );
  }

  @override
  Future<InstrumentReference?> fetchActiveInstrumentReference() async {
    var instRow = await _client
        .from('instruments')
        .select()
        .eq('is_active', true)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    instRow ??= await _client
        .from('instruments')
        .select()
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (instRow == null) return null;

    final instId = instRow['id'] as String;
    final results = await Future.wait([
      _client
          .from('answer_options')
          .select('option_label, score_value, option_order')
          .eq('instrument_id', instId)
          .order('option_order', ascending: true),
      _client
          .from('questions')
          .select(
            'question_code, question_text, dimension, question_order, is_reverse_scored',
          )
          .eq('instrument_id', instId)
          .eq('is_active', true)
          .order('question_order', ascending: true),
    ]);

    final options = results[0]
        .map(
          (o) => InstrumentOptionRef(
            label: o['option_label'] as String,
            scoreValue: (o['score_value'] as num).toDouble(),
            order: o['option_order'] as int,
          ),
        )
        .toList();

    final questions = results[1]
        .map(
          (q) => InstrumentQuestionRef(
            code: q['question_code'] as String,
            text: q['question_text'] as String,
            dimension: (q['dimension'] as String?)?.trim(),
            order: q['question_order'] as int,
            isReverseScored: q['is_reverse_scored'] as bool? ?? false,
          ),
        )
        .toList();

    return InstrumentReference(
      name: instRow['name'] as String,
      version: instRow['version'] as String,
      referenceTitle: instRow['reference_title'] as String?,
      referenceDoi: instRow['reference_doi'] as String?,
      scaleType: instRow['scale_type'] as String? ?? 'Likert',
      scaleCount: instRow['scale_count'] as int? ?? 4,
      options: List.unmodifiable(options),
      questions: List.unmodifiable(questions),
    );
  }
}
