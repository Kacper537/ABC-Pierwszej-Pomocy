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
  bool _isLoading = false;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _startRandomScenario() async {
    setState(() => _isLoading = true);

    try {
      final response = await supabase.from('scenarios').select();
      final List<Map<String, dynamic>> scenarios = List<Map<String, dynamic>>.from(response);

      if (scenarios.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Brak scenariuszy w bazie danych.')),
          );
        }
        return;
      }

      scenarios.shuffle();
      final randomScenario = scenarios.first;

      if (!mounted) return;

      // Odtwarzamy dźwięk syreny ambulansu!
      try {
        await _audioPlayer.play(AssetSource('sounds/alarm.mp3'));
      } catch (e) {
        debugPrint('Brak pliku dźwiękowego lub błąd audio: $e');
      }

      _showDispatchDialog(randomScenario);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Wystąpił błąd: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDispatchDialog(Map<String, dynamic> scenario) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.all(0),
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
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 0.5),
                ),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              scenario['title'] ?? 'Zdarzenie nagłe',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 14),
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
            onPressed: () {
              _audioPlayer.stop(); // Zatrzymujemy syrenę po wejściu do akcji
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ScenarioPlayScreen(scenario: scenario),
                ),
              );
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
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 55,
            backgroundColor: Colors.teal.shade50,
            child: Icon(Icons.medical_services_rounded, size: 60, color: Colors.teal.shade700),
          ),
          const SizedBox(height: 24),
          const Text(
            'Symulacja Ratownicza',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          const Text(
            'Zmierz się z realistycznymi wypadkami losowanymi z bazy.\n\nTwoje wybory będą miały realny wpływ na stan pacjenta, a na koniec instruktor podsumuje Twoją akcję.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 36),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _startRandomScenario,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 3,
              ),
              icon: _isLoading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.play_circle_fill, size: 28),
              label: Text(
                _isLoading ? 'Ładowanie wezwania...' : 'Zmierz się z wyzwaniem',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}