// Zasady punktacji i stopni ratowniczych.
// Te same zasady są w funkcji save_scenario_result w bazie - przy zmianie poprawić oba miejsca.

enum ScenarioResult { success, complications, failure }

ScenarioResult resultFromOutcome(String? outcome) {
  if (outcome == 'success') return ScenarioResult.success;
  if (outcome == 'complications') return ScenarioResult.complications;
  return ScenarioResult.failure;
}

// Sukces: 30 pkt bez błędów, każdy błąd -5 (od 25 do 15).
// Powikłania: 12 pkt przy jednym błędzie, każdy kolejny -3 (minimum 3).
// Porażka: 0 pkt.
int scenarioScore(ScenarioResult result, int errors) {
  switch (result) {
    case ScenarioResult.success:
      if (errors == 0) return 30;
      return (30 - 5 * errors).clamp(15, 25);
    case ScenarioResult.complications:
      final extraErrors = errors > 1 ? errors - 1 : 0;
      return (12 - 3 * extraErrors).clamp(3, 12);
    case ScenarioResult.failure:
      return 0;
  }
}

int quizPercent(int score, int total) {
  if (total <= 0) return 0;
  return (score / total * 100).round();
}

// Progi punktowe stopni 1-5.
const List<int> rankThresholds = [0, 150, 450, 1000, 2000];

int rankLevel(int points) {
  int level = 1;
  for (int i = 0; i < rankThresholds.length; i++) {
    if (points >= rankThresholds[i]) level = i + 1;
  }
  return level;
}

// Postęp w obrębie aktualnego stopnia (0.0-1.0).
double rankProgress(int points) {
  final level = rankLevel(points);
  if (level == rankThresholds.length) return 1.0;
  final start = rankThresholds[level - 1];
  final end = rankThresholds[level];
  return (points - start) / (end - start);
}
