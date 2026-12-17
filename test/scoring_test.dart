import 'package:flutter_test/flutter_test.dart';
import 'package:abc_pierwszej_pomocy/logic/scoring.dart';

void main() {
  group('Punktacja scenariusza', () {
    test('sukces bez błędów daje 30 pkt', () {
      expect(scenarioScore(ScenarioResult.success, 0), 30);
    });

    test('sukces: każdy błąd odejmuje 5 pkt, minimum 15', () {
      expect(scenarioScore(ScenarioResult.success, 1), 25);
      expect(scenarioScore(ScenarioResult.success, 2), 20);
      expect(scenarioScore(ScenarioResult.success, 3), 15);
      expect(scenarioScore(ScenarioResult.success, 6), 15);
    });

    test('powikłania: 12 pkt za jeden błąd, każdy kolejny -3, minimum 3', () {
      expect(scenarioScore(ScenarioResult.complications, 1), 12);
      expect(scenarioScore(ScenarioResult.complications, 2), 9);
      expect(scenarioScore(ScenarioResult.complications, 4), 3);
      expect(scenarioScore(ScenarioResult.complications, 6), 3);
    });

    test('porażka zawsze daje 0 pkt', () {
      expect(scenarioScore(ScenarioResult.failure, 0), 0);
      expect(scenarioScore(ScenarioResult.failure, 3), 0);
    });

    test('sukces zawsze jest wyżej punktowany niż powikłania', () {
      for (int errors = 0; errors <= 6; errors++) {
        expect(
          scenarioScore(ScenarioResult.success, errors),
          greaterThan(scenarioScore(ScenarioResult.complications, errors)),
        );
      }
    });

    test('więcej błędów nigdy nie daje więcej punktów', () {
      for (final result in ScenarioResult.values) {
        for (int errors = 0; errors < 6; errors++) {
          expect(
            scenarioScore(result, errors + 1),
            lessThanOrEqualTo(scenarioScore(result, errors)),
          );
        }
      }
    });

    test('wynik odczytany z kolumny outcome', () {
      expect(resultFromOutcome('success'), ScenarioResult.success);
      expect(resultFromOutcome('complications'), ScenarioResult.complications);
      expect(resultFromOutcome('failure'), ScenarioResult.failure);
      expect(resultFromOutcome(null), ScenarioResult.failure);
    });
  });

  group('Quiz', () {
    test('procent poprawnych odpowiedzi', () {
      expect(quizPercent(9, 15), 60);
      expect(quizPercent(15, 15), 100);
      expect(quizPercent(0, 15), 0);
      expect(quizPercent(0, 0), 0);
    });
  });

  group('Stopnie ratownicze', () {
    test('progi punktowe stopni', () {
      expect(rankLevel(0), 1);
      expect(rankLevel(149), 1);
      expect(rankLevel(150), 2);
      expect(rankLevel(450), 3);
      expect(rankLevel(1000), 4);
      expect(rankLevel(1999), 4);
      expect(rankLevel(2000), 5);
      expect(rankLevel(10000), 5);
    });

    test('postęp w obrębie stopnia', () {
      expect(rankProgress(0), 0.0);
      expect(rankProgress(75), 0.5);
      expect(rankProgress(300), 0.5);
      expect(rankProgress(2500), 1.0);
    });
  });
}
