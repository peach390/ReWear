/// Categoria deciziei finale (evită verificările fragile pe text în UI).
enum DecisionType { buy, wait, skip }

/// Reprezintă o singură întrebare din chestionarul decizional.
class DecisionQuestion {
  final String id;
  final String text;
  final bool favorableAnswer;
  final bool isEliminatory;
  final String? eliminatoryMessage;
  final String? negativeReason;

  const DecisionQuestion({
    required this.id,
    required this.text,
    required this.favorableAnswer,
    this.isEliminatory = false,
    this.eliminatoryMessage,
    this.negativeReason,
  });
}

/// Rezultatul complet al evaluării unui articol vestimentar.
class EvaluationResult {
  final DecisionType type;
  final String verdict;
  final int score;
  final int maxScore;
  final bool isEliminated;
  final List<String> reasons;

  const EvaluationResult({
    required this.type,
    required this.verdict,
    required this.score,
    required this.maxScore,
    required this.isEliminated,
    required this.reasons,
  });
}

const List<DecisionQuestion> decisionQuestions = [
  DecisionQuestion(
    id: 'Q1',
    text: 'Ai nevoie de acest articol?',
    favorableAnswer: true,
    negativeReason: 'Nu ai nevoie de acest articol acum.',
  ),
  DecisionQuestion(
    id: 'Q2',
    text: 'Se potrivește în garderoba ta?',
    favorableAnswer: true,
    negativeReason: 'Nu se potrivește în garderoba ta.',
  ),
  DecisionQuestion(
    id: 'Q3',
    text: 'Ai cu ce să îl asortezi?',
    favorableAnswer: true,
    negativeReason: 'Nu ai cu ce să îl asortezi.',
  ),
  DecisionQuestion(
    id: 'Q4',
    text: 'Ai un articol similar cu acesta?',
    favorableAnswer: false,
    negativeReason: 'Ai deja un articol similar.',
  ),
  DecisionQuestion(
    id: 'Q5',
    text: 'Merită articolul la preț întreg?',
    favorableAnswer: true,
    negativeReason: 'Nu merită la preț întreg.',
  ),
  DecisionQuestion(
    id: 'Q6',
    text: 'Îți rămân bani după ce îl iei?',
    favorableAnswer: true,
    isEliminatory: true,
    eliminatoryMessage: 'Nu cumpăra, nu ai bani suficienți!',
    negativeReason: 'Nu îți rămân suficienți bani după achiziție.',
  ),
];

/// Scorul maxim posibil (numărul total de întrebări, inclusiv Q6).
int get maxScore => decisionQuestions.length;

/// Returnează întrebările sub forma id -> text, pentru afișare în UI.
Map<String, String> getQuestions() {
  return {
    for (final question in decisionQuestions) question.id: question.text,
  };
}

/// Verifică faptul că toate întrebările au răspuns și nu există ID-uri invalide.
void validateAnswers(Map<String, bool> answers) {
  if (answers.isEmpty) {
    throw ArgumentError('Răspunsurile nu pot fi goale.');
  }

  final validIds = {for (final question in decisionQuestions) question.id};
  final unknownIds =
      answers.keys.where((id) => !validIds.contains(id)).toList();
  if (unknownIds.isNotEmpty) {
    throw ArgumentError(
      'Întrebări necunoscute: ${unknownIds.join(', ')}.',
    );
  }

  final missingIds = decisionQuestions
      .map((question) => question.id)
      .where((id) => !answers.containsKey(id))
      .toList();
  if (missingIds.isNotEmpty) {
    throw ArgumentError(
      'Lipsesc răspunsuri pentru: ${missingIds.join(', ')}.',
    );
  }
}

int _calculateScore(Map<String, bool> answers) {
  int score = 0;
  for (final question in decisionQuestions) {
    if (answers[question.id] == question.favorableAnswer) {
      score++;
    }
  }
  return score;
}

DecisionQuestion? _findTriggeredEliminatory(Map<String, bool> answers) {
  for (final question in decisionQuestions) {
    if (question.isEliminatory &&
        answers[question.id] != question.favorableAnswer) {
      return question;
    }
  }
  return null;
}

List<String> _collectReasons(Map<String, bool> answers) {
  final reasons = <String>[];
  for (final question in decisionQuestions) {
    final reason = question.negativeReason;
    if (answers[question.id] != question.favorableAnswer && reason != null) {
      reasons.add(reason);
    }
  }
  return reasons;
}

/// Calculează scorul pe baza unui set validat de răspunsuri.
int calculateScore(Map<String, bool> answers) {
  validateAnswers(answers);
  return _calculateScore(answers);
}

/// Verifică dacă o regulă eliminatorie (ex. Q6) a fost încălcată.
bool isEliminated(Map<String, bool> answers) {
  validateAnswers(answers);
  return _findTriggeredEliminatory(answers) != null;
}

/// Transformă scorul într-o categorie de decizie, verificând limitele valide.
DecisionType getDecisionType(int score) {
  if (score < 0 || score > maxScore) {
    throw RangeError.range(score, 0, maxScore, 'score');
  }
  if (score >= 5) {
    return DecisionType.buy;
  } else if (score >= 3) {
    return DecisionType.wait;
  } else {
    return DecisionType.skip;
  }
}

/// Returnează mesajul verdictului pentru un scor valid (0..maxScore).
String getVerdict(int score) {
  return switch (getDecisionType(score)) {
    DecisionType.buy => 'Ia-l! Este o achiziție bine gândită.',
    DecisionType.wait => 'Mai gândește-te: așteaptă 30 de zile și reevaluează.',
    DecisionType.skip => 'Nu cumpăra acum. Pare un impuls momentan.',
  };
}

/// Evaluează răspunsurile și întoarce rezultatul complet al deciziei.
EvaluationResult evaluate(Map<String, bool> answers) {
  validateAnswers(answers);

  final score = _calculateScore(answers);
  final reasons = List<String>.unmodifiable(_collectReasons(answers));
  final eliminatoryQuestion = _findTriggeredEliminatory(answers);

  if (eliminatoryQuestion != null) {
    return EvaluationResult(
      type: DecisionType.skip,
      verdict: eliminatoryQuestion.eliminatoryMessage ??
          'Nu cumpăra acum. Pare un impuls momentan.',
      score: score,
      maxScore: maxScore,
      isEliminated: true,
      reasons: reasons,
    );
  }

  final type = getDecisionType(score);
  return EvaluationResult(
    type: type,
    verdict: getVerdict(score),
    score: score,
    maxScore: maxScore,
    isEliminated: false,
    reasons: reasons,
  );
}
