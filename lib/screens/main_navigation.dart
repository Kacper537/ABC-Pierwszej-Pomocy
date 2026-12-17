import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'learning_screen.dart';
import 'quiz_screen.dart';
import 'scenario_screen.dart';
import 'profile_screen.dart';

// Główny układ aplikacji: górny pasek, dolne menu z 5 zakładkami i ekran wybranej zakładki.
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

    // Systemowy przycisk wstecz w telefonie: z zakładki wraca na ekran główny,
    // a dopiero z ekranu głównego zamyka aplikację
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _changeTab(0);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.red.shade700,
          centerTitle: true,
          // strzałka powrotu na ekran główny (na samym ekranie głównym jej nie ma)
          leading: _currentIndex == 0
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  tooltip: 'Wróć do ekranu głównego',
                  onPressed: () => _changeTab(0),
                ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/icon/logo.png',
                height: 28,
              ), // logo aplikacji (serce z EKG)
              const SizedBox(width: 8),
              const Text(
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
        bottomNavigationBar: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: const Color(0xFF1E293B),
            indicatorColor: Colors.red.shade600,
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const IconThemeData(color: Colors.white, size: 24);
              }
              return const IconThemeData(color: Colors.white70, size: 22);
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                );
              }
              return const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: _changeTab,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Główna'),
              NavigationDestination(
                icon: Icon(Icons.menu_book),
                label: 'Nauka',
              ),
              NavigationDestination(icon: Icon(Icons.quiz), label: 'Quizy'),
              NavigationDestination(
                icon: Icon(Icons.medical_services),
                label: 'Scenariusze',
              ),
              NavigationDestination(icon: Icon(Icons.person), label: 'Profil'),
            ],
          ),
        ),
      ),
    );
  }
}
