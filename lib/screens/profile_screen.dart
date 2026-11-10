import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSignUpMode = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wypełnij adres e-mail i hasło.')),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hasło musi mieć co najmniej 6 znaków.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_isSignUpMode) {
        final res = await supabase.auth.signUp(email: email, password: password);
        if (res.user != null) {
          // Upewniamy się, że wiersz w tabeli profiles istnieje od momentu rejestracji!
          await supabase.from('profiles').upsert({
            'id': res.user!.id,
            'username': email.split('@').first,
            'total_points': 0,
          });
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Konto zostało pomyślnie utworzone!')),
          );
        }
      } else {
        await supabase.auth.signInWithPassword(email: email, password: password);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Zalogowano pomyślnie!')),
          );
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Wystąpił błąd: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleSignOut() async {
    setState(() => _isLoading = true);
    await supabase.auth.signOut();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<Map<String, dynamic>> _fetchUserData(String userId) async {
    // 1. Pobieramy profil lub tworzymy go, jeśli jeszcze go nie było
    var profile = await supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (profile == null) {
      await supabase.from('profiles').upsert({
        'id': userId,
        'total_points': 0,
      });
      profile = await supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
    }

    // 2. Pobieramy podejścia do quizów
    final attempts = await supabase
        .from('user_quiz_attempts')
        .select('score, total_questions')
        .eq('user_id', userId);

    final attemptsList = attempts as List<dynamic>;
    int averageAccuracy = 0;

    if (attemptsList.isNotEmpty) {
      double totalPercentage = 0;
      for (var attempt in attemptsList) {
        final score = attempt['score'] as int? ?? 0;
        final total = attempt['total_questions'] as int? ?? 1;
        totalPercentage += (score / total) * 100;
      }
      averageAccuracy = (totalPercentage / attemptsList.length).round();
    }

    return {
      'points': profile?['total_points'] ?? 0,
      'quizzesCount': attemptsList.length,
      'averageAccuracy': averageAccuracy,
    };
  }

  // Precyzyjne wyliczanie 5 medycznych stopni i postępu
  Map<String, dynamic> _calculateRank(int points) {
    if (points >= 501) {
      return {
        'level': 5,
        'title': 'Koordynator Medyczny / Instruktor',
        'icon': Icons.military_tech,
        'gradient': [Colors.amber.shade700, Colors.red.shade900],
        'badgeColor': Colors.amber.shade100,
        'badgeTextColor': Colors.amber.shade900,
        'progress': 1.0,
        'currentInLevel': points,
        'neededInLevel': 501,
        'next': 'Osiągnięto najwyższy stopień ratowniczy!',
      };
    } else if (points >= 251) {
      final currentInLevel = points - 250;
      final span = 250; // 500 - 250
      return {
        'level': 4,
        'title': 'Kwalifikowany Ratownik (KPP)',
        'icon': Icons.security,
        'gradient': [Colors.blueGrey.shade700, Colors.blueGrey.shade900],
        'badgeColor': Colors.blueGrey.shade100,
        'badgeTextColor': Colors.blueGrey.shade900,
        'progress': currentInLevel / span,
        'currentInLevel': points,
        'neededInLevel': 501,
        'next': 'Brakuje ${501 - points} pkt do stopnia Instruktora',
      };
    } else if (points >= 101) {
      final currentInLevel = points - 100;
      final span = 150; // 250 - 100
      return {
        'level': 3,
        'title': 'Młodszy Ratownik',
        'icon': Icons.health_and_safety,
        'gradient': [Colors.teal.shade600, Colors.teal.shade900],
        'badgeColor': Colors.teal.shade100,
        'badgeTextColor': Colors.teal.shade900,
        'progress': currentInLevel / span,
        'currentInLevel': points,
        'neededInLevel': 251,
        'next': 'Brakuje ${251 - points} pkt do Ratownika KPP',
      };
    } else if (points >= 31) {
      final currentInLevel = points - 30;
      final span = 70; // 100 - 30
      return {
        'level': 2,
        'title': 'Udzielający Pierwszej Pomocy',
        'icon': Icons.volunteer_activism,
        'gradient': [Colors.green.shade600, Colors.green.shade900],
        'badgeColor': Colors.green.shade100,
        'badgeTextColor': Colors.green.shade900,
        'progress': currentInLevel / span,
        'currentInLevel': points,
        'neededInLevel': 101,
        'next': 'Brakuje ${101 - points} pkt do Młodszego Ratownika',
      };
    } else {
      return {
        'level': 1,
        'title': 'Obserwator',
        'icon': Icons.visibility,
        'gradient': [Colors.indigo.shade400, Colors.indigo.shade800],
        'badgeColor': Colors.indigo.shade100,
        'badgeTextColor': Colors.indigo.shade900,
        'progress': points / 30,
        'currentInLevel': points,
        'neededInLevel': 31,
        'next': 'Brakuje ${31 - points} pkt do Pierwszej Pomocy',
      };
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = supabase.auth.currentUser;

    if (currentUser != null) {
      return _buildLoggedInView(currentUser);
    } else {
      return _buildAuthForm();
    }
  }

  Widget _buildLoggedInView(User user) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchUserData(user.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final int points = snapshot.data?['points'] ?? 0;
        final int totalQuizzes = snapshot.data?['quizzesCount'] ?? 0;
        final int accuracy = snapshot.data?['averageAccuracy'] ?? 0;
        final rank = _calculateRank(points);

        // Dodano RefreshIndicator - przeciągnij palcem w dół, by odświeżyć punkty!
        return RefreshIndicator(
          onRefresh: () async {
            setState(() {});
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // 1. Zmodernizowana karta Odznaki Ratowniczej (Gradient + Tarcza)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: rank['gradient'] as List<Color>,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: (rank['gradient'][0] as Color).withOpacity(0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Nagłówek karty z numerem poziomu
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: rank['badgeColor'] as Color,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'STOPIEŃ ${rank['level']} / 5',
                              style: TextStyle(
                                color: rank['badgeTextColor'] as Color,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          Text(
                            '$points PKT',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Centralna ikona odznaki w świetlistym okręgu
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.15),
                          border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                        ),
                        child: Icon(
                          rank['icon'] as IconData,
                          size: 46,
                          color: Colors.white,
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Tytuł stopnia
                      Text(
                        rank['title'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        user.email ?? '',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),

                      const SizedBox(height: 18),

                      // Dopracowany pasek postępu
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (rank['progress'] as double).clamp(0.0, 1.0),
                          backgroundColor: Colors.white.withOpacity(0.2),
                          color: Colors.white,
                          minHeight: 8,
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Opis następnego celu
                      Text(
                        rank['next'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 2. Kafelki ze statystykami
              Row(
                children: [
                  Expanded(child: _buildStatBox('Zebrane punkty', '$points', Icons.star_rounded, Colors.amber.shade700)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatBox('Rozwiązane quizy', '$totalQuizzes', Icons.quiz_outlined, Colors.blue.shade700)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildStatBox('Średnia skuteczność', '$accuracy%', Icons.track_changes_rounded, Colors.green.shade700)),
                ],
              ),

              const SizedBox(height: 30),

              // Przycisk wylogowania
              OutlinedButton.icon(
                onPressed: _isLoading ? null : _handleSignOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.logout, size: 20),
                label: _isLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Wyloguj się', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.black54, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthForm() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              _isSignUpMode ? Icons.person_add_alt_1 : Icons.lock_outline,
              size: 64,
              color: Colors.red.shade700,
            ),
            const SizedBox(height: 16),
            Text(
              _isSignUpMode ? 'Utwórz nowe konto' : 'Zaloguj się',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _isSignUpMode
                  ? 'Załóż konto, aby zdobywać stopnie ratownicze i śledzić postępy.'
                  : 'Witaj ponownie! Zaloguj się, aby kontynuować postępy.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Adres E-mail',
                prefixIcon: const Icon(Icons.email_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Hasło (min. 6 znaków)',
                prefixIcon: const Icon(Icons.lock_outline),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading ? null : _handleAuth,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      _isSignUpMode ? 'Zarejestruj się' : 'Zaloguj się',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                setState(() {
                  _isSignUpMode = !_isSignUpMode;
                });
              },
              child: Text(
                _isSignUpMode ? 'Masz już konto? Zaloguj się' : 'Nie masz konta? Zarejestruj się',
                style: TextStyle(color: Colors.red.shade700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}