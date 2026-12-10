import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSignUpMode = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Podaj adres e-mail.';
    final emailRegex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (!emailRegex.hasMatch(email)) return 'Wpisz poprawny adres e-mail.';
    return null;
  }

  String _translateAuthError(String raw) {
    final msg = raw.toLowerCase();
    if (msg.contains('invalid login credentials')) {
      return 'Nieprawidłowy adres e-mail lub hasło.';
    }
    if (msg.contains('user already registered')) {
      return 'Konto o tym adresie e-mail już istnieje.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Potwierdź adres e-mail, klikając link w skrzynce.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Zbyt wiele prób. Odczekaj chwilę.';
    }
    return 'Wystąpił błąd autoryzacji. Spróbuj ponownie.';
  }

  Future<void> _handleAuth() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    setState(() => _isLoading = true);

    try {
      if (_isSignUpMode) {
        final res = await supabase.auth.signUp(email: email, password: password);
        if (res.user != null) {
          try {
            await supabase.from('profiles').upsert({
              'id': res.user!.id,
              'username': email.split('@').first,
              'total_points': 0,
            });
          } catch (_) {}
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
          SnackBar(content: Text(_translateAuthError(e.message)), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      debugPrint('Błąd logowania: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Brak połączenia z serwerem.'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showChangePasswordDialog(User user) async {
    final formKey = GlobalKey<FormState>();
    String currentPass = '';
    String newPass = '';
    String? dialogError;
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Zmiana hasła'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Aktualne hasło'),
                  onChanged: (v) => currentPass = v.trim(),
                  validator: (v) =>
                      (v?.trim().isEmpty ?? true) ? 'Wpisz aktualne hasło.' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Nowe hasło (min. 6 znaków)'),
                  onChanged: (v) => newPass = v.trim(),
                  validator: (v) {
                    final val = v?.trim() ?? '';
                    if (val.length < 6) return 'Minimum 6 znaków.';
                    if (val == currentPass) return 'Nowe hasło musi być inne.';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Powtórz nowe hasło'),
                  validator: (v) =>
                      v?.trim() != newPass ? 'Hasła nie są identyczne.' : null,
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 10),
                  Text(dialogError!, style: const TextStyle(color: Colors.red, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx),
              child: const Text('Anuluj'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      if (user.email == null) return;
                      setDialogState(() {
                        isSaving = true;
                        dialogError = null;
                      });
                      try {
                        // Najpierw sprawdzamy aktualne hasło, potem ustawiamy nowe
                        await supabase.auth.signInWithPassword(
                          email: user.email!,
                          password: currentPass,
                        );
                        await supabase.auth.updateUser(
                          UserAttributes(password: newPass),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Hasło zostało zmienione!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      } on AuthException catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          dialogError = e.message.toLowerCase().contains('invalid login')
                              ? 'Aktualne hasło jest nieprawidłowe.'
                              : _translateAuthError(e.message);
                        });
                      } catch (_) {
                        setDialogState(() {
                          isSaving = false;
                          dialogError = 'Błąd połączenia z serwerem.';
                        });
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Zapisz'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleSignOut() async {
    setState(() => _isLoading = true);
    await supabase.auth.signOut();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<Map<String, dynamic>> _fetchUserData(String userId) async {
    int points = 0;
    int quizzesCount = 0;
    int quizAccuracy = 0;
    int scenariosCount = 0;
    int scenarioAccuracy = 0;
    int savedPatients = 0;
    List<dynamic> recentScenarios = [];

    // 1. Bezpieczne pobranie punktów z profiles
    try {
      final profile = await supabase
          .from('profiles')
          .select('total_points')
          .eq('id', userId)
          .maybeSingle();

      points = (profile?['total_points'] as int?) ?? 0;
    } catch (e) {
      debugPrint('Błąd pobierania profiles: $e');
    }

    // 2. Bezpieczne pobranie quizów
    try {
      final quizAttempts = await supabase
          .from('user_quiz_attempts')
          .select('score, total_questions')
          .eq('user_id', userId);

      final quizList = quizAttempts as List<dynamic>;
      quizzesCount = quizList.length;

      if (quizList.isNotEmpty) {
        double totalQuizPct = 0;
        for (var a in quizList) {
          final s = a['score'] as int? ?? 0;
          final t = a['total_questions'] as int? ?? 1;
          totalQuizPct += (s / t) * 100;
        }
        quizAccuracy = (totalQuizPct / quizList.length).round();
      }
    } catch (e) {
      debugPrint('Błąd pobierania user_quiz_attempts: $e');
    }

    // 3. Bezpieczne pobranie scenariuszy (bez wymagania kolumny created_at)
    try {
      final scenarioAttempts = await supabase
          .from('user_scenario_attempts')
          .select()
          .eq('user_id', userId)
          .order('id', ascending: false);

      final scenarioList = scenarioAttempts as List<dynamic>;
      scenariosCount = scenarioList.length;
      recentScenarios = scenarioList.take(3).toList();

      if (scenarioList.isNotEmpty) {
        double totalScenarioPct = 0;
        for (var a in scenarioList) {
          // Obsługa obu wariantów kolumny (is_successful lub is_successfull)
          final bool isSuccess = (a['is_successful'] == true) || (a['is_successfull'] == true);
          if (isSuccess) savedPatients++;

          final int sc = (a['score'] as int?) ?? (isSuccess ? 25 : 0);
          final double pct = (sc / 30.0 * 100).clamp(0.0, 100.0);
          totalScenarioPct += pct;
        }
        scenarioAccuracy = (totalScenarioPct / scenarioList.length).round();
      }
    } catch (e) {
      debugPrint('Błąd pobierania user_scenario_attempts: $e');
    }

    return {
      'points': points,
      'quizzesCount': quizzesCount,
      'quizAccuracy': quizAccuracy,
      'scenariosCount': scenariosCount,
      'scenarioAccuracy': scenarioAccuracy,
      'savedPatients': savedPatients,
      'recentScenarios': recentScenarios,
    };
  }

  Map<String, dynamic> _calculateRank(int points) {
    if (points >= 2000) {
      return {
        'level': 5,
        'title': 'Instruktor Ratownictwa Medycznego',
        'icon': Icons.military_tech_rounded,
        'gradient': [Colors.amber.shade700, Colors.red.shade900],
        'badgeColor': Colors.amber.shade100,
        'badgeTextColor': Colors.amber.shade900,
        'progress': 1.0,
        'next': 'Osiągnięto najwyższy stopień instruktorski!',
      };
    } else if (points >= 1000) {
      final inLevel = points - 1000;
      const span = 1000;
      return {
        'level': 4,
        'title': 'Kwalifikowany Ratownik (KPP)',
        'icon': Icons.security_rounded,
        'gradient': [Colors.blueGrey.shade700, Colors.blueGrey.shade900],
        'badgeColor': Colors.blueGrey.shade100,
        'badgeTextColor': Colors.blueGrey.shade900,
        'progress': inLevel / span,
        'next': 'Brakuje ${2000 - points} pkt do stopnia Instruktora',
      };
    } else if (points >= 450) {
      final inLevel = points - 450;
      const span = 550;
      return {
        'level': 3,
        'title': 'Młodszy Ratownik',
        'icon': Icons.health_and_safety_rounded,
        'gradient': [Colors.teal.shade600, Colors.teal.shade900],
        'badgeColor': Colors.teal.shade100,
        'badgeTextColor': Colors.teal.shade900,
        'progress': inLevel / span,
        'next': 'Brakuje ${1000 - points} pkt do Ratownika KPP',
      };
    } else if (points >= 150) {
      final inLevel = points - 150;
      const span = 300;
      return {
        'level': 2,
        'title': 'Udzielający Pierwszej Pomocy',
        'icon': Icons.volunteer_activism_rounded,
        'gradient': [Colors.green.shade600, Colors.green.shade900],
        'badgeColor': Colors.green.shade100,
        'badgeTextColor': Colors.green.shade900,
        'progress': inLevel / span,
        'next': 'Brakuje ${450 - points} pkt do Młodszego Ratownika',
      };
    } else {
      return {
        'level': 1,
        'title': 'Obserwator',
        'icon': Icons.visibility_rounded,
        'gradient': [Colors.indigo.shade500, Colors.indigo.shade900],
        'badgeColor': Colors.indigo.shade100,
        'badgeTextColor': Colors.indigo.shade900,
        'progress': points / 150,
        'next': 'Brakuje ${150 - points} pkt do Pierwszej Pomocy',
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
        final int quizzesCount = snapshot.data?['quizzesCount'] ?? 0;
        final int quizAccuracy = snapshot.data?['quizAccuracy'] ?? 0;
        final int scenariosCount = snapshot.data?['scenariosCount'] ?? 0;
        final int scenarioAccuracy = snapshot.data?['scenarioAccuracy'] ?? 0;
        final int savedPatients = snapshot.data?['savedPatients'] ?? 0;
        final List<dynamic> recentScenarios = snapshot.data?['recentScenarios'] ?? [];

        final rank = _calculateRank(points);

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // 1. KARTA STOPNIA RATOWNICZEGO (ODZNAKA)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: rank['gradient'] as List<Color>,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: (rank['gradient'][0] as Color).withOpacity(0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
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
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'AKTYWNY RATOWNIK',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.15),
                          border: Border.all(color: Colors.white.withOpacity(0.3), width: 2),
                        ),
                        child: Icon(rank['icon'] as IconData, size: 48, color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        rank['title'],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email ?? '',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      const SizedBox(height: 16),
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

              const SizedBox(height: 18),

              // 2. WYRÓŻNIONY, DUŻY KAFEL ZEBRANYCH PUNKTÓW (CENTRALNY BANER)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.amber.shade600, Colors.amber.shade800],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.shade800.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.stars_rounded, color: Colors.white, size: 36),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ZEBRANE PUNKTY DOŚWIADCZENIA',
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$points PKT',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // 3. STATYSTYKI SZCZEGÓŁOWE: SIATKA 2x2
              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.quiz_rounded,
                      iconColor: Colors.blue.shade700,
                      bgColor: Colors.blue.shade50,
                      title: 'Quizy wiedzy',
                      value: '$quizzesCount',
                      subtitle: 'Średnia: $quizAccuracy%',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.medical_services_rounded,
                      iconColor: Colors.teal.shade700,
                      bgColor: Colors.teal.shade50,
                      title: 'Scenariusze',
                      value: '$scenariosCount',
                      subtitle: 'Średnia: $scenarioAccuracy%',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.favorite_rounded,
                      iconColor: Colors.red.shade700,
                      bgColor: Colors.red.shade50,
                      title: 'Uratowani ludzie',
                      value: '$savedPatients',
                      subtitle: 'Ukończone z sukcesem',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricTile(
                      icon: Icons.speed_rounded,
                      iconColor: Colors.purple.shade700,
                      bgColor: Colors.purple.shade50,
                      title: 'Wszystkie próby',
                      value: '${quizzesCount + scenariosCount}',
                      subtitle: 'Łączna aktywność',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // 4. HISTORIA OSTATNICH RAPORTÓW AI
              if (recentScenarios.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(Icons.history_edu_rounded, size: 22, color: Colors.blueGrey.shade700),
                    const SizedBox(width: 8),
                    const Text(
                      'Ostatnie analizy Instruktora AI',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...recentScenarios.map((attempt) {
                  final bool isSuccess = (attempt['is_successful'] == true) || (attempt['is_successfull'] == true);
                  final String? feedback = attempt['ai_feedback'];

                  return Card(
                    elevation: 1,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: ExpansionTile(
                      leading: CircleAvatar(
                        backgroundColor: isSuccess ? Colors.green.shade50 : Colors.red.shade50,
                        child: Icon(
                          isSuccess ? Icons.check_circle_rounded : Icons.cancel_rounded,
                          color: isSuccess ? Colors.green.shade700 : Colors.red.shade700,
                        ),
                      ),
                      title: Text(
                        isSuccess ? 'Akcja zakończona sukcesem' : 'Akcja z powikłaniami / błędem',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: const Text('Dotknij, aby rozwinąć uwagi instruktora AI', style: TextStyle(fontSize: 12)),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: feedback != null && feedback.isNotEmpty
                              ? MarkdownBody(
                                  data: feedback,
                                  styleSheet: MarkdownStyleSheet(
                                    h3: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blue.shade900),
                                    p: const TextStyle(fontSize: 13, height: 1.4),
                                  ),
                                )
                              : const Text('Brak zapisanego raportu dla tej próby.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 14),
              ],

            OutlinedButton.icon(
              onPressed: () => _showChangePasswordDialog(user),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.blueGrey.shade700,
                side: BorderSide(color: Colors.blueGrey.shade200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.lock_reset, size: 20),
              label: const Text('Zmień hasło', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 10),

              // 5. PRZYCISK WYLOGOWANIA
              OutlinedButton.icon(
                onPressed: _isLoading ? null : _handleSignOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade200),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.logout, size: 20),
                label: _isLoading
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Wyloguj się', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMetricTile({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: bgColor,
                  radius: 18,
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthForm() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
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
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
                decoration: InputDecoration(
                  labelText: 'Adres E-mail',
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                validator: (v) =>
                    (v?.trim().length ?? 0) < 6 ? 'Hasło musi mieć min. 6 znaków.' : null,
                decoration: InputDecoration(
                  labelText: 'Hasło (min. 6 znaków)',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (_isSignUpMode) ...[
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: _obscureConfirmPassword,
                  validator: (v) => v?.trim() != _passwordController.text.trim()
                      ? 'Hasła nie są identyczne.'
                      : null,
                  decoration: InputDecoration(
                    labelText: 'Powtórz hasło',
                    prefixIcon: const Icon(Icons.lock_reset),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(
                        () => _obscureConfirmPassword = !_obscureConfirmPassword,
                      ),
                    ),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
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
                    _formKey.currentState?.reset();
                    _confirmPasswordController.clear();
                  });
                },
                child: Text(
                  _isSignUpMode
                      ? 'Masz już konto? Zaloguj się'
                      : 'Nie masz konta? Zarejestruj się',
                  style: TextStyle(color: Colors.red.shade700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}