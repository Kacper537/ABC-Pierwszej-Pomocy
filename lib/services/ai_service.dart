import 'dart:async';
import 'package:flutter/foundation.dart';
import '../config/supabase_config.dart';

// Raport instruktora AI. Aplikacja wysyła przebieg scenariusza do funkcji serwerowej
// Supabase "ai-feedback", która trzyma klucz Gemini i odpytuje model.
class AiService {
  // Zwraca raport w Markdown albo null, gdy się nie udało.
  static Future<String?> generateFeedback({
    required String scenarioTitle,
    required String scenarioDescription,
    required List<String> pathTaken,
    required List<bool> stepCorrect,
    required String outcome,
  }) async {
    try {
      final res = await supabase.functions.invoke('ai-feedback', body: {
        'scenarioTitle': scenarioTitle,
        'scenarioDescription': scenarioDescription,
        'pathTaken': pathTaken,
        'stepCorrect': stepCorrect,
        'outcome': outcome,
      }).timeout(const Duration(seconds: 40));

      final feedback = res.data is Map ? res.data['feedback'] : null;
      return feedback is String && feedback.isNotEmpty ? feedback : null;
    } catch (e) {
      debugPrint('Błąd raportu AI: $e');
      return null;
    }
  }
}
