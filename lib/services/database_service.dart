import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

// Wszystkie operacje na bazie Supabase. Ekrany korzystają tylko z tych funkcji.
// Punkty zapisują funkcje w bazie (save_quiz_result, save_scenario_result), które same
// sprawdzają odpowiedzi, więc z aplikacji nie da się dopisać sobie punktów.
class DatabaseService {
  // Zalogowany użytkownik albo null, gdy nikt nie jest zalogowany
  static User? get currentUser => supabase.auth.currentUser;

  // Konto użytkownika

  // Profil w tabeli profiles tworzy po rejestracji trigger w bazie (handle_new_user)
  static Future<void> signUp(String email, String password) async {
    await supabase.auth.signUp(email: email, password: password);
  }

  static Future<void> signIn(String email, String password) async {
    await supabase.auth.signInWithPassword(email: email, password: password);
  }

  static Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  // Najpierw logujemy się aktualnym hasłem (sprawdzenie, czy jest dobre), potem ustawiamy nowe
  static Future<void> changePassword(String email, String currentPassword, String newPassword) async {
    await supabase.auth.signInWithPassword(email: email, password: currentPassword);
    await supabase.auth.updateUser(UserAttributes(password: newPassword));
  }

  // Moduł nauki

  static Future<List<Map<String, dynamic>>> getArticles() async {
    final res = await supabase.from('learning_articles').select().order('id', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  // Quiz

  static Future<List<String>> getCategories() async {
    final res = await supabase.from('questions').select('category');
    final categories = <String>{};
    for (final row in res) {
      final category = (row['category'] as String?)?.trim();
      if (category != null && category.isNotEmpty) categories.add(category);
    }
    return categories.toList();
  }

  static Future<List<Map<String, dynamic>>> getQuestions({String? category}) async {
    final res = category != null
        ? await supabase.from('questions').select('*, answers(*)').eq('category', category)
        : await supabase.from('questions').select('*, answers(*)');
    return List<Map<String, dynamic>>.from(res);
  }

  // Zapisuje wynik quizu; zwraca punkty policzone przez bazę
  static Future<int> saveQuizResult(List<int> answerIds, int totalQuestions) async {
    final res = await supabase.rpc('save_quiz_result', params: {
      'p_answer_ids': answerIds,
      'p_total_questions': totalQuestions,
    });
    return res as int;
  }

  // Scenariusze

  static Future<List<Map<String, dynamic>>> getScenarios() async {
    final res = await supabase.from('scenarios').select().order('id', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getScenarioNodes(int scenarioId) async {
    final res = await supabase
        .from('scenario_nodes')
        .select()
        .eq('scenario_id', scenarioId)
        .order('id', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  // Wszystkie wybory wychodzące z podanych węzłów
  static Future<List<Map<String, dynamic>>> getChoices(List<int> nodeIds) async {
    if (nodeIds.isEmpty) return [];
    final res = await supabase.from('scenario_choices').select().inFilter('node_id', nodeIds);
    return List<Map<String, dynamic>>.from(res);
  }

  // Najlepszy wynik w każdym rozegranym scenariuszu: id scenariusza -> punkty
  static Future<Map<int, int>> getBestScenarioScores(String userId) async {
    final res = await supabase
        .from('user_scenario_attempts')
        .select('scenario_id, score')
        .eq('user_id', userId);
    final best = <int, int>{};
    for (final row in res) {
      final id = row['scenario_id'] as int?;
      final score = (row['score'] as int?) ?? 0;
      if (id != null && score >= (best[id] ?? 0)) best[id] = score;
    }
    return best;
  }

  // Zapisuje wynik scenariusza. Baza sama przechodzi ścieżkę wyborów i liczy punkty.
  static Future<int> saveScenarioResult({
    required int scenarioId,
    required List<int> choiceIds,
    required bool timedOut,
    String? aiFeedback,
  }) async {
    final res = await supabase.rpc('save_scenario_result', params: {
      'p_scenario_id': scenarioId,
      'p_choice_ids': choiceIds,
      'p_timed_out': timedOut,
      'p_ai_feedback': aiFeedback,
    });
    return res as int;
  }

  // Profil i statystyki

  static Future<int> getPoints(String userId) async {
    final profile = await supabase
        .from('profiles')
        .select('total_points')
        .eq('id', userId)
        .maybeSingle();
    return (profile?['total_points'] as int?) ?? 0;
  }

  static Future<List<Map<String, dynamic>>> getQuizAttempts(String userId) async {
    final res = await supabase
        .from('user_quiz_attempts')
        .select('score, total_questions')
        .eq('user_id', userId);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getScenarioAttempts(String userId) async {
    final res = await supabase
        .from('user_scenario_attempts')
        .select()
        .eq('user_id', userId)
        .order('id', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<Map<int, String>> getScenarioTitles() async {
    final res = await supabase.from('scenarios').select('id, title');
    return {for (final s in res) s['id'] as int: (s['title'] ?? '').toString()};
  }
}
