import 'package:flutter/material.dart';
import '../config/supabase_config.dart';

class ScenarioScreen extends StatelessWidget {
  const ScenarioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: supabase.from('scenarios').select(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Błąd: ${snapshot.error}'));
        }

        final scenarios = snapshot.data ?? [];
        if (scenarios.isEmpty) {
          return const Center(child: Text('Brak scenariuszy w bazie.'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: scenarios.length,
          itemBuilder: (context, index) {
            final sc = scenarios[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: Colors.blue, size: 36),
                title: Text(sc['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(sc['description']),
                trailing: ElevatedButton(
                  onPressed: () {},
                  child: const Text('Start'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}