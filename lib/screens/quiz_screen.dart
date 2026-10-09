import 'package:flutter/material.dart';
import 'quiz_play_screen.dart';

class QuizScreen extends StatelessWidget {
  const QuizScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.orange.shade100,
            child: Icon(Icons.quiz, size: 55, color: Colors.orange.shade800),
          ),
          const SizedBox(height: 24),
          const Text(
            'Quiz Wiedzy Ratowniczej',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          const Text(
            'Sprawdź swoją wiedzę z zakresu pierwszej pomocy przedmedycznej.\n\nLosujemy 15 pytań z ogólnej puli, na odpowiedź masz 30 sekund. Po każdej odpowiedzi otrzymasz wyjaśnienie, a na końcu quizu podsumowanie wyników.\n\nPowodzenia!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 14),
          ),
          const SizedBox(height: 36),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                // Otwieramy ekran z grą w quiz
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const QuizPlayScreen(questionsLimit: 15)),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
              label: const Text(
                'Rozpocznij Quiz',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}