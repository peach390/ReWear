import 'package:flutter_test/flutter_test.dart';
import 'package:rewear/logic/question_verification.dart';

Map<String, bool> _buildAnswers({
  bool q1 = true,
  bool q2 = true,
  bool q3 = true,
  bool q4 = false,
  bool q5 = true,
  bool q6 = true,
}) {
  return {
    'Q1': q1,
    'Q2': q2,
    'Q3': q3,
    'Q4': q4,
    'Q5': q5,
    'Q6': q6,
  };
}

void main() {
  group('getQuestions', () {
    test('returns all 6 questions with non-empty text', () {
      final result = getQuestions();

      expect(result.length, 6);
      expect(result.keys, containsAll(['Q1', 'Q2', 'Q3', 'Q4', 'Q5', 'Q6']));
      for (final text in result.values) {
        expect(text.trim(), isNotEmpty);
      }
    });
  });

  group('evaluate - happy path', () {
    test('returns buy with max score when all answers are favorable', () {
      final result = evaluate(_buildAnswers());

      expect(result.type, DecisionType.buy);
      expect(result.verdict, 'Ia-l! Este o achiziție bine gândită.');
      expect(result.score, 6);
      expect(result.maxScore, maxScore);
      expect(result.isEliminated, isFalse);
      expect(result.reasons, isEmpty);
    });

    test('returns wait when score is 4', () {
      final result = evaluate(_buildAnswers(q1: false, q5: false));

      expect(result.type, DecisionType.wait);
      expect(
        result.verdict,
        'Mai gândește-te: așteaptă 30 de zile și reevaluează.',
      );
      expect(result.score, 4);
      expect(result.isEliminated, isFalse);
      expect(result.reasons.length, 2);
    });

    test('returns skip when score is low even if Q6 is true', () {
      final result = evaluate(
        _buildAnswers(q1: false, q2: false, q3: false, q5: false),
      );

      expect(result.type, DecisionType.skip);
      expect(result.verdict, 'Nu cumpăra acum. Pare un impuls momentan.');
      expect(result.score, 2);
      expect(result.isEliminated, isFalse);
      expect(result.reasons.length, 4);
    });
  });

  group('eliminatory rule (Q6)', () {
    test('eliminates purchase even when Q1-Q5 are favorable', () {
      final result = evaluate(_buildAnswers(q6: false));

      expect(result.type, DecisionType.skip);
      expect(result.verdict, 'Nu cumpăra, nu ai bani suficienți!');
      expect(result.score, 5);
      expect(result.maxScore, 6);
      expect(result.isEliminated, isTrue);
      expect(
        result.reasons,
        contains('Nu îți rămân suficienți bani după achiziție.'),
      );
    });

    test('isEliminated reflects Q6 value correctly', () {
      expect(isEliminated(_buildAnswers(q6: false)), isTrue);
      expect(isEliminated(_buildAnswers(q6: true)), isFalse);
    });
  });

  group('boundary and inverted question cases', () {
    test('threshold between buy and wait (5 vs 4)', () {
      expect(getDecisionType(5), DecisionType.buy);
      expect(getDecisionType(4), DecisionType.wait);
    });

    test('threshold between wait and skip (3 vs 2)', () {
      expect(getDecisionType(3), DecisionType.wait);
      expect(getDecisionType(2), DecisionType.skip);
    });

    test('extreme valid scores (0 and 6)', () {
      expect(getDecisionType(0), DecisionType.skip);
      expect(getDecisionType(6), DecisionType.buy);
      expect(getVerdict(0), 'Nu cumpăra acum. Pare un impuls momentan.');
      expect(getVerdict(6), 'Ia-l! Este o achiziție bine gândită.');
    });

    test('Q4 is inverted: false increases score and true adds reason', () {
      final withSimilar = evaluate(_buildAnswers(q4: true));
      final withoutSimilar = evaluate(_buildAnswers(q4: false));

      expect(withoutSimilar.score - withSimilar.score, 1);
      expect(withSimilar.reasons, contains('Ai deja un articol similar.'));
      expect(withoutSimilar.reasons, isEmpty);
    });

    test('reasons list returned by evaluate is unmodifiable', () {
      final result = evaluate(_buildAnswers(q1: false));

      expect(() => result.reasons.add('alt motiv'), throwsUnsupportedError);
    });
  });

  group('input validation (robustness)', () {
    test('throws ArgumentError when answers map is empty', () {
      expect(() => validateAnswers({}), throwsArgumentError);
      expect(() => calculateScore({}), throwsArgumentError);
      expect(() => isEliminated({}), throwsArgumentError);
      expect(() => evaluate({}), throwsArgumentError);
    });

    test('throws ArgumentError when a regular question is missing', () {
      final answers = _buildAnswers()..remove('Q3');

      expect(() => evaluate(answers), throwsArgumentError);
      expect(() => calculateScore(answers), throwsArgumentError);
    });

    test('throws ArgumentError when eliminatory question Q6 is missing', () {
      final answers = _buildAnswers()..remove('Q6');

      expect(() => isEliminated(answers), throwsArgumentError);
      expect(() => evaluate(answers), throwsArgumentError);
    });

    test('throws ArgumentError when an unknown question ID is provided', () {
      final answers = _buildAnswers()..['Q99'] = true;

      expect(() => evaluate(answers), throwsArgumentError);
    });

    test('throws RangeError for scores outside 0..maxScore', () {
      expect(() => getDecisionType(-1), throwsRangeError);
      expect(() => getDecisionType(maxScore + 1), throwsRangeError);
      expect(() => getVerdict(-1), throwsRangeError);
      expect(() => getVerdict(maxScore + 1), throwsRangeError);
    });
  });
}
