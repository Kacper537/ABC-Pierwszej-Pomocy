import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import '../config/supabase_config.dart';
import 'scenario_play_screen.dart';

class ScenarioScreen extends StatefulWidget {
  const ScenarioScreen({super.key});

  @override
  State<ScenarioScreen> createState() => _ScenarioScreenState();
}

class _ScenarioScreenState extends State<ScenarioScreen> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isLoading = true;
  List<Map<String, dynamic>> _scenarios = [];
  Map<int, int> _bestScores = {}; // scenario_id -> maksymalny wynik

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final scenariosRes = await supabase
          .from('scenarios')
          .select()
          .order('id', ascending: true);

      final Map<int, int> bestScores = {};
      final user = supabase.auth.currentUser;

      if (user != null) {
        final attemptsRes = await supabase
            .from('user_scenario_attempts')
            .select('scenario_id, score')
            .eq('user_id', user.id);

        for (final row in attemptsRes as List<dynamic>) {
          final id = row['scenario_id'] as int?;
          final score = (row['score'] as int?) ?? 0;
          if (id != null &&
              (!bestScores.containsKey(id) || score > bestScores[id]!)) {
            bestScores[id] = score;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _scenarios = List<Map<String, dynamic>>.from(scenariosRes);
        _bestScores = bestScores;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Wystąpił błąd: $e')),
        );
      }
    }
  }

  Future<void> _startScenario(Map<String, dynamic> scenario) async {
    try {
      await _audioPlayer.play(AssetSource('sounds/alarm.mp3'));
    } catch (e) {
      debugPrint('Brak pliku dźwiękowego lub błąd audio: $e');
    }
    if (mounted) _showDispatchDialog(scenario);
  }

  void _startRandomScenario() {
    if (_scenarios.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Brak scenariuszy w bazie danych.')),
      );
      return;
    }

    // Najpierw losujemy spośród jeszcze nieodkrytych wezwań
    final undiscovered =
        _scenarios.where((s) => !_bestScores.containsKey(s['id'])).toList();
    final pool = undiscovered.isNotEmpty ? undiscovered : List.of(_scenarios);
    pool.shuffle();
    _startScenario(pool.first);
  }

  void _showDispatchDialog(Map<String, dynamic> scenario) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: EdgeInsets.zero,
        title: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          decoration: BoxDecoration(
            color: Colors.red.shade800,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: const Row(
            children: [
              Icon(Icons.emergency, color: Colors.white, size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'WEZWANIE ALARMOWE',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Zgłoszenie ze stanowiska dyspozytora:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade100),
              ),
              child: Text(
                scenario['description'] ?? '',
                style: const TextStyle(fontSize: 14, height: 1.4, color: Colors.black87),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Liczy się każda sekunda. Twoje decyzje zadecydują o życiu poszkodowanego.',
              style: TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.all(16),
        actions: [
          TextButton(
            onPressed: () {
              _audioPlayer.stop();
              Navigator.pop(ctx);
            },
            child: const Text('Anuluj', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              _audioPlayer.stop();
              Navigator.pop(ctx);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ScenarioPlayScreen(scenario: scenario),
                ),
              );
              if (mounted) _loadData();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade800,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.flash_on, size: 20),
            label: const Text('Przyjmuję wezwanie', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final total = _scenarios.length;
    final unlockedCount = _bestScores.length;

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Górna karta z postępem i przyciskiem losowania
          Card(
            color: Colors.teal.shade700,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.medical_services_rounded, color: Colors.white, size: 32),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Symulacja Ratownicza',
                              style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Odblokowane przypadki: $unlockedCount / $total',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: total > 0 ? unlockedCount / total : 0,
                      backgroundColor: Colors.white24,
                      color: Colors.white,
                      minHeight: 7,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _startRandomScenario,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.teal.shade800,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.play_circle_fill, size: 24),
                    label: const Text(
                      'Losuj nowe wezwanie',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),
          const Text(
            'Katalog wezwań',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          ..._scenarios.asMap().entries.map((entry) {
            final index = entry.key;
            final scenario = entry.value;
            final int? id = scenario['id'] as int?;
            final bool unlocked = id != null && _bestScores.containsKey(id);
            final int bestScore = unlocked ? _bestScores[id]! : 0;

            final Color statusColor = bestScore >= 20
                ? Colors.green.shade700
                : (bestScore > 0 ? Colors.orange.shade700 : Colors.red.shade700);

            return Card(
              elevation: unlocked ? 1.5 : 0.5,
              color: unlocked ? Colors.white : Colors.grey.shade100,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: unlocked ? statusColor.withAlpha(30) : Colors.grey.shade300,
                  child: Icon(
                    unlocked ? Icons.check_circle_outline : Icons.lock_outline,
                    color: unlocked ? statusColor : Colors.grey.shade600,
                  ),
                ),
                title: Text(
                  unlocked ? (scenario['title'] ?? 'Scenariusz') : 'Nieznane wezwanie #${index + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: unlocked ? Colors.black87 : Colors.black54,
                  ),
                ),
                subtitle: Text(
                  unlocked
                      ? 'Najlepszy wynik: $bestScore / 30 pkt'
                      : 'Wylosuj w symulacji, aby odblokować',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: unlocked ? statusColor : Colors.black45,
                    fontWeight: unlocked ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                trailing: unlocked
                    ? Icon(Icons.replay_rounded, color: Colors.teal.shade700)
                    : null,
                onTap: () {
                  if (unlocked) {
                    _startScenario(scenario);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Wylosuj najpierw to wezwanie przyciskiem na górze!')),
                    );
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}