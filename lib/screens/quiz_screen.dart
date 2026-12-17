import 'package:flutter/material.dart';
import '../services/database_service.dart';
import 'quiz_play_screen.dart';

// Wybór quizu: mieszany (ze wszystkich pytań) albo z jednej kategorii.
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Future<List<String>> _categoriesFuture;

  // Kategorie w kolejności wyświetlania, z ikoną i kolorem kafelka.
  // Nazwy muszą być takie same jak w kolumnie questions.category.
  static final Map<String, Map<String, dynamic>> _categoryStyles = {
    'Bezpieczeństwo i ocena': {'icon': Icons.shield_outlined, 'color': Colors.indigo},
    'RKO i AED': {'icon': Icons.favorite_rounded, 'color': Colors.red},
    'Zadławienia i drogi oddechowe': {'icon': Icons.air_rounded, 'color': Colors.lightBlue},
    'Pozycja boczna i przytomność': {'icon': Icons.airline_seat_flat_rounded, 'color': Colors.teal},
    'Krwotoki, rany i wstrząs': {'icon': Icons.bloodtype_rounded, 'color': Colors.deepOrange},
    'Stany nagłe internistyczne': {'icon': Icons.monitor_heart_rounded, 'color': Colors.purple},
    'Urazy, oparzenia i zatrucia': {'icon': Icons.healing_rounded, 'color': Colors.amber},
  };

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _fetchCategories();
  }

  // Kategorie z bazy w kolejności z _categoryStyles. Nowe, nieznane kategorie trafiają na koniec.
  Future<List<String>> _fetchCategories() async {
    final fromDb = await DatabaseService.getCategories();
    final known = _categoryStyles.keys.where(fromDb.contains);
    final other = fromDb.where((c) => !_categoryStyles.containsKey(c));
    return [...known, ...other];
  }

  void _refreshCategories() {
    setState(() {
      _categoriesFuture = _fetchCategories();
    });
  }

  void _startQuiz({String? category}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuizPlayScreen(category: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _refreshCategories(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Quiz mieszany
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange.shade700, Colors.deepOrange.shade700],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.shade200,
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.shuffle_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quiz mieszany',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              '15 losowych pytań ze wszystkich kategorii • 30 s na odpowiedź',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => _startQuiz(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.deepOrange.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 24),
                    label: const Text(
                      'Losuj z całej puli',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          const Row(
            children: [
              Icon(Icons.category_outlined, size: 20, color: Colors.black87),
              SizedBox(width: 8),
              Text(
                'Lub wybierz konkretny obszar',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Przećwicz wybrane zagadnienie przed pełnym testem.',
            style: TextStyle(fontSize: 13, color: Colors.black54),
          ),
          const SizedBox(height: 12),

          // Lista kategorii pobrana z bazy
          FutureBuilder<List<String>>(
            future: _categoriesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (snapshot.hasError) {
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text(
                          'Nie udało się pobrać listy kategorii.',
                          style: TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _refreshCategories,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Spróbuj ponownie'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final categories = snapshot.data ?? [];
              if (categories.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'Brak przypisanych kategorii w bazie.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                );
              }

              return Column(
                children: categories.map((name) {
                  final style = _categoryStyles[name] ??
                      {'icon': Icons.quiz_outlined, 'color': Colors.blueGrey};
                  final MaterialColor color = style['color'];

                  return Card(
                    elevation: 1.5,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      leading: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: color.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(style['icon'], color: color.shade700, size: 26),
                      ),
                      title: Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      trailing: Icon(
                        Icons.play_circle_fill_rounded,
                        color: color.shade700,
                        size: 30,
                      ),
                      onTap: () => _startQuiz(category: name),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}