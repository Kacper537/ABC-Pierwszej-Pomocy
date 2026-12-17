import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../logic/scoring.dart';
import '../services/database_service.dart';

// Profil: bez logowania formularz logowania/rejestracji, po zalogowaniu
// stopień ratowniczy, punkty, statystyki i ostatnie raporty AI.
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

  bool _isSignUpMode = false; // false = logowanie, true = rejestracja
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  // statystyki zalogowanego użytkownika (pobierane ponownie przy odświeżeniu)
  String? _cachedUserId;
  Future<Map<String, dynamic>>? _userDataFuture;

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

  // Supabase zwraca błędy po angielsku, tłumaczymy najczęstsze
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
    if (msg.contains('should be different')) {
      return 'Nowe hasło musi się różnić od obecnego.';
    }
    if (msg.contains('password')) {
      return 'Hasło jest za słabe. Użyj co najmniej 6 znaków.';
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
        await DatabaseService.signUp(email, password);
        // gdy w Supabase włączone jest potwierdzanie e-maila, po rejestracji nikt nie jest zalogowany
        final needsConfirmation = DatabaseService.currentUser == null;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(needsConfirmation
                  ? 'Konto utworzone. Potwierdź adres e-mail linkiem z wiadomości, a potem się zaloguj.'
                  : 'Konto zostało pomyślnie utworzone!'),
            ),
          );
        }
      } else {
        await DatabaseService.signIn(email, password);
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
                        await DatabaseService.changePassword(user.email!, currentPass, newPass);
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
    _cachedUserId = null;
    _userDataFuture = null;
    try {
      await DatabaseService.signOut();
    } catch (e) {
      debugPrint('Błąd wylogowania: $e'); // sesja na urządzeniu i tak zostaje usunięta
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<Map<String, dynamic>> _fetchUserData(String userId) async {
    final points = await DatabaseService.getPoints(userId);
    final quizzes = await DatabaseService.getQuizAttempts(userId);
    final scenarios = await DatabaseService.getScenarioAttempts(userId);
    final scenarioTitles = await DatabaseService.getScenarioTitles();

    // Średni wynik quizów w procentach
    int quizAccuracy = 0;
    if (quizzes.isNotEmpty) {
      final sum = quizzes.fold<int>(
        0,
        (acc, q) => acc + quizPercent(q['score'] as int, q['total_questions'] as int),
      );
      quizAccuracy = (sum / quizzes.length).round();
    }

    // Średni wynik scenariuszy (30 pkt = 100%) i liczba zakończonych sukcesem
    int scenarioAccuracy = 0;
    int savedPatients = 0;
    if (scenarios.isNotEmpty) {
      int sum = 0;
      for (final a in scenarios) {
        if (a['is_successful'] == true) savedPatients++;
        sum += quizPercent((a['score'] as int?) ?? 0, 30);
      }
      scenarioAccuracy = (sum / scenarios.length).round();
    }

    return {
      'points': points,
      'quizzesCount': quizzes.length,
      'quizAccuracy': quizAccuracy,
      'scenariosCount': scenarios.length,
      'scenarioAccuracy': scenarioAccuracy,
      'savedPatients': savedPatients,
      'recentScenarios': scenarios.take(3).toList(),
      'scenarioTitles': scenarioTitles,
    };
  }

  // Wygląd stopni 1-5 (progi punktowe są w logic/scoring.dart)
  static final List<Map<String, dynamic>> _ranks = [
    {'title': 'Obserwator', 'icon': Icons.visibility_rounded, 'color': Colors.indigo},
    {'title': 'Udzielający Pierwszej Pomocy', 'icon': Icons.volunteer_activism_rounded, 'color': Colors.green},
    {'title': 'Młodszy Ratownik', 'icon': Icons.health_and_safety_rounded, 'color': Colors.teal},
    {'title': 'Kwalifikowany Ratownik (KPP)', 'icon': Icons.security_rounded, 'color': Colors.blueGrey},
    {'title': 'Instruktor Ratownictwa Medycznego', 'icon': Icons.military_tech_rounded, 'color': Colors.amber},
  ];

  Map<String, dynamic> _calculateRank(int points) {
    final level = rankLevel(points);
    final rank = _ranks[level - 1];
    final MaterialColor color = rank['color'];
    final bool isMax = level == _ranks.length;

    return {
      'level': level,
      'title': rank['title'],
      'icon': rank['icon'],
      'gradient': isMax
          ? [Colors.amber.shade700, Colors.red.shade900]
          : [color.shade600, color.shade900],
      'badgeColor': color.shade100,
      'badgeTextColor': color.shade900,
      'progress': rankProgress(points),
      'next': isMax
          ? 'Osiągnięto najwyższy stopień instruktorski!'
          : 'Brakuje ${rankThresholds[level] - points} pkt do stopnia: ${_ranks[level]['title']}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = DatabaseService.currentUser;

    if (currentUser != null) {
      return _buildLoggedInView(currentUser);
    } else {
      return _buildAuthForm();
    }
  }

  Widget _buildLoggedInView(User user) {
    // Statystyki pobieramy raz, a nie przy każdym przerysowaniu ekranu
    if (_cachedUserId != user.id || _userDataFuture == null) {
      _cachedUserId = user.id;
      _userDataFuture = _fetchUserData(user.id);
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _userDataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          debugPrint('Błąd ładowania profilu: ${snapshot.error}');
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Nie udało się pobrać statystyk. Sprawdź połączenie z internetem.'),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => setState(() => _userDataFuture = null),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Spróbuj ponownie'),
                ),
                TextButton(onPressed: _handleSignOut, child: const Text('Wyloguj się')),
              ],
            ),
          );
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
          onRefresh: () async => setState(() => _userDataFuture = null),
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // Karta stopnia z paskiem postępu do następnego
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
                      color: (rank['gradient'][0] as Color).withValues(alpha: 0.35),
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
                              color: Colors.white.withValues(alpha: 0.15),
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
                          color: Colors.white.withValues(alpha: 0.15),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 2),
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
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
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

              // Suma punktów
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
                      color: Colors.amber.shade800.withValues(alpha: 0.3),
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
                        color: Colors.white.withValues(alpha: 0.2),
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

              // Statystyki 2x2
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

              // 3 ostatnie scenariusze z raportem AI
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
                  final bool isSuccess = attempt['is_successful'] == true;
                  final String? feedback = attempt['ai_feedback'];

                final Map<int, String> scenarioTitles =
                (snapshot.data?['scenarioTitles'] as Map<int, String>?) ?? {};
                final String sTitle = scenarioTitles[attempt['scenario_id']] ?? '';
                final int sScore = (attempt['score'] as int?) ?? 0;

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
                        sTitle.isNotEmpty
                            ? '$sTitle ($sScore/30 pkt)'
                            : (isSuccess ? 'Akcja zakończona sukcesem' : 'Akcja z powikłaniami / błędem'),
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
                  labelText: 'Adres e-mail',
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