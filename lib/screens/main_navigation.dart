import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'learning_screen.dart';
import 'quiz_screen.dart';
import 'scenario_screen.dart';
import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  void _changeTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(onNavigateToTab: _changeTab),
      const LearningScreen(),
      const QuizScreen(),
      const ScenarioScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.red.shade700,
        centerTitle: true,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.health_and_safety, color: Colors.white, size: 28),
            SizedBox(width: 8),
            Text(
              'ABC Pierwszej Pomocy',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 19,
              ),
            ),
          ],
        ),
      ),
      body: screens[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (int index) => _changeTab(index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Główna'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Nauka'),
          NavigationDestination(icon: Icon(Icons.quiz), label: 'Quizy'),
          NavigationDestination(icon: Icon(Icons.medical_services), label: 'Scenariusze'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}