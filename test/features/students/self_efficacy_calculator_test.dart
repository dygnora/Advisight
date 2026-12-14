import 'package:advisight/features/students/data/datasources/self_efficacy_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SelfEfficacyCalculator', () {
    final options = [
      {'id': 'o1', 'instrument_id': 'inst-1', 'score_value': 1.0},
      {'id': 'o2', 'instrument_id': 'inst-1', 'score_value': 2.0},
      {'id': 'o3', 'instrument_id': 'inst-1', 'score_value': 3.0},
      {'id': 'o4', 'instrument_id': 'inst-1', 'score_value': 4.0},
    ];

    test('computes 1-4 scale mean and dimension averages respecting reverse scoring', () {
      final questions = [
        {
          'id': 'q1',
          'instrument_id': 'inst-1',
          'dimension': 'D1',
          'is_reverse_scored': false,
          'is_active': true,
        },
        {
          'id': 'q2',
          'instrument_id': 'inst-1',
          'dimension': 'D1',
          'is_reverse_scored': true,
          'is_active': true,
        },
        {
          'id': 'q3',
          'instrument_id': 'inst-1',
          'dimension': 'D2',
          'is_reverse_scored': false,
          'is_active': null, // null must default to active=true
        },
        {
          'id': 'q4',
          'instrument_id': 'inst-1',
          'dimension': 'D2',
          'is_reverse_scored': false,
          'is_active': false, // inactive must be ignored
        },
      ];
      final answers = [
        {'question_id': 'q1', 'answer_option_id': 'o4'}, // 4.0
        {'question_id': 'q2', 'answer_option_id': 'o1'}, // (4+1)-1 = 4.0
        {'question_id': 'q3', 'answer_option_id': 'o2'}, // 2.0
        {'question_id': 'q4', 'answer_option_id': 'o1'}, // ignored
      ];

      final grouped = SelfEfficacyCalculator.groupActiveQuestionsByInstrument(
        questions,
      );
      expect(grouped['inst-1']?.length, 3);

      final result = SelfEfficacyCalculator.compute(
        activeQuestions: grouped['inst-1']!,
        answerOptions: options,
        answers: answers,
      );

      expect(result.answeredCount, 3);
      expect(result.totalActiveQuestions, 3);
      expect(result.averageScore, closeTo(10.0 / 3.0, 1e-9));
      expect(
        result.averageScore! >= 1.0 && result.averageScore! <= 4.0,
        isTrue,
      );
      expect(result.dimensionScores['D1'], closeTo(4.0, 1e-9));
      expect(result.dimensionScores['D2'], closeTo(2.0, 1e-9));
    });

    test('produces exact 1.00-4.00 bounds (not 0-100 normalized index)', () {
      final questions = [
        {'id': 'q1', 'dimension': 'D1', 'is_reverse_scored': false},
        {'id': 'q2', 'dimension': 'D1', 'is_reverse_scored': false},
      ];

      final minResult = SelfEfficacyCalculator.compute(
        activeQuestions: questions,
        answerOptions: options,
        answers: const [
          {'question_id': 'q1', 'answer_option_id': 'o1'},
          {'question_id': 'q2', 'answer_option_id': 'o1'},
        ],
      );
      final maxResult = SelfEfficacyCalculator.compute(
        activeQuestions: questions,
        answerOptions: options,
        answers: const [
          {'question_id': 'q1', 'answer_option_id': 'o4'},
          {'question_id': 'q2', 'answer_option_id': 'o4'},
        ],
      );

      expect(minResult.averageScore, closeTo(1.0, 1e-9));
      expect(maxResult.averageScore, closeTo(4.0, 1e-9));
    });

    test('tracks partial answers descriptively without coercing missing items to 0', () {
      final questions = [
        {'id': 'q1', 'dimension': 'D1', 'is_reverse_scored': false},
        {'id': 'q2', 'dimension': 'D1', 'is_reverse_scored': false},
      ];
      final answers = [
        {'question_id': 'q1', 'answer_option_id': 'o3'},
      ];

      final result = SelfEfficacyCalculator.compute(
        activeQuestions: questions,
        answerOptions: options,
        answers: answers,
      );

      expect(result.answeredCount, 1);
      expect(result.totalActiveQuestions, 2);
      expect(result.averageScore, closeTo(3.0, 1e-9));
    });

    test(
      'returns null averageScore (never 0) when answers or options are missing',
      () {
        final questions = [
          {'id': 'q1', 'dimension': 'D1', 'is_reverse_scored': false},
        ];

        final noAnswers = SelfEfficacyCalculator.compute(
          activeQuestions: questions,
          answerOptions: options,
          answers: const [],
        );
        expect(noAnswers.answeredCount, 0);
        expect(noAnswers.totalActiveQuestions, 1);
        expect(noAnswers.averageScore, isNull);

        final noQuestions = SelfEfficacyCalculator.compute(
          activeQuestions: const [],
          answerOptions: options,
          answers: const [],
        );
        expect(noQuestions.totalActiveQuestions, 0);
        expect(noQuestions.averageScore, isNull);

        final malformedOptions = SelfEfficacyCalculator.compute(
          activeQuestions: questions,
          answerOptions: const [
            {'id': 'o1', 'score_value': null},
          ],
          answers: const [
            {'question_id': 'q1', 'answer_option_id': 'o1'},
          ],
        );
        expect(malformedOptions.answeredCount, 0);
        expect(malformedOptions.averageScore, isNull);
      },
    );
  });
}
