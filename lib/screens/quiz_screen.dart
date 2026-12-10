import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import 'quiz_play_screen.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Future<List<String>> _categoriesFuture;

  // Logiczna kolejność kategorii ratowniczych
  static const List<String> _preferredOrder = [
    'Bezpieczeństwo i ocena',
    'RKO i AED',
    'Zadławienia i drogi oddechowe',
    'Pozycja boczna i przytomność',
    'Krwotoki, rany i wstrząs',
    'Stany nagłe internistyczne',
    'Urazy, oparzenia i zatrucia',
  ];

  @override
  void initState() {
    super.initState();
    _categoriesFuture = _fetchCategories();
  }

  Future<List<String>> _fetchCategories() async {
    final response = await supabase.from('questions').select('category');
    final List<dynamic> rows = response as List<dynamic>;

    final Set<String> categories = {};
    for (final row in rows) {
      final raw = (row['category'] as String?)?.trim();
      if (raw != null && raw.isNotEmpty) {
        categories.add(raw);
      }
    }

    final List<String> sorted = categories.toList()
      ..sort((a, b) {
        final idxA = _preferredOrder.indexOf(a);
        final idxB = _preferredOrder.indexOf(b);
        if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
        if (idxA != -1) return -1;
        if (idxB != -1) return 1;
        return a.compareTo(b);
      });

    return sorted;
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
        builder: (context) => QuizPlayScreen(
          questionsLimit: 15,
          category: category,
        ),
      ),
    );
  }

  ({IconData icon, Color color, Color bgColor}) _styleForCategory(String name) {
    switch (name) {
      case 'Bezpieczeństwo i ocena':
        return (
          icon: Icons.shield_outlined,
          color: Colors.indigo.shade700,
          bgColor: Colors.indigo.shade50,
        );
      case 'RKO i AED':
        return (
          icon: Icons.favorite_rounded,
          color: Colors.red.shade700,
          bgColor: Colors.red.shade50,
        );
      case 'Zadławienia i drogi oddechowe':
        return (
          icon: Icons.air_rounded,
          color: Colors.lightBlue.shade700,
          bgColor: Colors.lightBlue.shade50,
        );
      case 'Pozycja boczna i przytomność':
        return (
          icon: Icons.airline_seat_flat_rounded,
          color: Colors.teal.shade700,
          bgColor: Colors.teal.shade50,
        );
      case 'Krwotoki, rany i wstrząs':
        return (
          icon: Icons.bloodtype_rounded,
          color: Colors.deepOrange.shade700,
          bgColor: Colors.deepOrange.shade50,
        );
      case 'Stany nagłe internistyczne':
        return (
          icon: Icons.monitor_heart_rounded,
          color: Colors.purple.shade700,
          bgColor: Colors.purple.shade50,
        );
      case 'Urazy, oparzenia i zatrucia':
        return (
          icon: Icons.healing_rounded,
          color: Colors.amber.shade800,
          bgColor: Colors.amber.shade50,
        );
      default:
        return (
          icon: Icons.quiz_outlined,
          color: Colors.blueGrey.shade700,
          bgColor: Colors.blueGrey.shade50,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => _refreshCategories(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Główna karta — Quiz mieszany z całej puli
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

          // 2. Nagłówek sekcji kategorii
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

          // 3. Dynamiczna lista kategorii z Supabase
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
                  final style = _styleForCategory(name);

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
                          color: style.bgColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(style.icon, color: style.color, size: 26),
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
                        color: style.color,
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