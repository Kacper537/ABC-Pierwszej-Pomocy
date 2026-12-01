import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AiInstructorService {
  static final String _geminiApiKey = 'AQ.Ab8RN6K08xgkiqA3FtmD1aVoeDJWjavDM0cheHYk25pG9q9NBw';

  // Błyskawiczny model bez długiego opóźnienia "thinking" (~2 sekundy odpowiedzi)
  static const String _model = 'gemini-3.5-flash-lite';

  /// Generuje obiektywną, niezależną ocenę akcji ratowniczej wyłącznie na podstawie decyzji gracza
  static Future<String> generateFeedback({
    required String scenarioTitle,
    required String scenarioDescription,
    required List<String> pathTaken,
  }) async {
    final apiKey = _geminiApiKey.trim();

    if (apiKey.isEmpty) {
      return '⚠️ **Brak klucza API Gemini**\n\nWklej swój klucz w pliku `ai_instructor_service.dart`.';
    }

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent?key=$apiKey',
    );

    final stepsFormatted = pathTaken.asMap().entries.map((e) {
      return '${e.key + 1}. "${e.value}"';
    }).join('\n');

    final prompt = '''
Jesteś certyfikowanym, obiektywnym instruktorem i egzaminatorem pierwszej pomocy Europejskiej Rady Resuscytacji (ERC).
Użytkownik właśnie podjął ciąg decyzji ratowniczych w interaktywnej symulacji.

Oto dane zdarzenia:
- Zgłoszenie/Wypadek: "$scenarioTitle"
- Sytuacja wyjściowa: "$scenarioDescription"

CHRONOLOGICZNA ŚCIEŻKA DZIAŁAŃ PODJĘTYCH PRZEZ RATOWNIKA:
$stepsFormatted

TWOJE ZADANIE:
Dokonaj samodzielnej, całkowicie obiektywnej oceny merytorycznej powyższych działań pod kątem standardów pierwszej pomocy przedmedycznej (ERC/BLS/ITLS). Przeanalizuj ciąg przyczynowo-skutkowy: które decyzje były wzorowe, które były błędami i do czego w rzeczywistości doprowadziły.

Zastosuj dokładnie poniższy przejrzysty układ Markdown:

### 🩺 Co zostało zrobione prawidłowo
(Wskaż konkretne, dobre odruchy ratownika z powyższej listy)

### ⚠️ Błędy i zagrożenia dla poszkodowanego
(Wskaż konkretne pomyłki, wahania lub zaniechania oraz ich realne konsekwencje medyczne. Jeśli wszystkie decyzje były optymalne, podkreśl bezbłędne opanowanie procedur)

### 💡 Złota zasada ratownika
(Jedno mocne, kluczowe zdanie podsumowujące, co bezwzględnie zapamiętać z tego wypadku w prawdziwym życiu)
''';

    try {
      final response = await http
          .post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.3,
            'maxOutputTokens': 2500,
          }
        }),
      )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final candidates = data['candidates'] as List?;
        if (candidates != null && candidates.isNotEmpty) {
          final content = candidates[0]['content'];
          final parts = content['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            return parts[0]['text'] as String;
          }
        }
        return 'Nie udało się przetworzyć odpowiedzi od sztucznej inteligencji.';
      } else {
        debugPrint('BŁĄD GEMINI: Kod ${response.statusCode} - ${response.body}');
        return 'Błąd serwera analizy AI (${response.statusCode}). Spróbuj ponownie za chwilę.';
      }
    } on TimeoutException catch (e) {
      debugPrint('Timeout połączenia z Gemini: $e');
      return '⏱️ **Przekroczono czas oczekiwania**\n\nSerwer AI odpowiada zbyt wolno. Spróbuj ponownie za chwilę.';
    } catch (e) {
      debugPrint('Błąd połączenia z Gemini: $e');
      return '📡 **Brak połączenia z siecią**\n\nUpewnij się, że masz włączony internet w urządzeniu.';
    }
  }
}