const Map<String, String> questions = {
    "Q1": "Ai nevoie de acest articol?",
  "Q2": "Se potrivește în garderoba ta?",
  "Q3": "Ai cu ce să îl asortezi?",
  "Q4": "Ai un articol similar cu acesta?",
  "Q5": "Merită articolul la preț întreg?",
  "Q6": "Îți rămân bani după ce îl iei?",
};

const Map<String, bool> favorableAnswers = {
  "Q1": true,
  "Q2": true,
  "Q3": true,
  "Q4": false,
  "Q5": true,
  "Q6": true,
};

const List<String> eliminatory = ["Q6"];

Map<String, String> getQuestions() {
    return questions;
}

int calculateScore(Map<String, bool> answers){
    int score = 0;
    for(final q in questions.keys){
        if (favorableAnswers[q] == answers[q]) {
      score++;
    }
    return score;
    }
}

bool isEliminated(Map<String, bool> answers) {
  for (final q in eliminatory) {
    if (favorableAnswers[q] != answers[q]) {
      return true;
    }
  }
  return false;
}

String getVerdict(int score) {
  if (score >= 5) {
    return "Ia-l! Este o achiziție bine gândită.";
  } else if (score >= 3) {
    return "Mai gândește-te: așteaptă 30 de zile și reevaluează.";
  } else {
    return "Nu cumpăra acum. Pare un impuls momentan.";
  }
}

// Funcția principală, cea pe care o apelează Colega 1
String evaluate(Map<String, bool> answers) {
  if (isEliminated(answers)) {
    return "Nu cumpăra, nu ai bani suficienți!";
  }
  return getVerdict(calculateScore(answers));
}