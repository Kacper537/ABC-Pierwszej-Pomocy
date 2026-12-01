import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../config/supabase_config.dart';
import '../ai_instructor_service.dart';

enum ScenarioResult { success, complications, failure }

class ScenarioPlayScreen extends StatefulWidget {
  final Map<String, dynamic> scenario;

  const ScenarioPlayScreen({super.key, required this.scenario});

  @override
  State<ScenarioPlayScreen> createState() => _ScenarioPlayScreenState();
}

class _ScenarioPlayScreenState extends State<ScenarioPlayScreen> {
  bool _isLoading = true;

  List<Map<String, dynamic>> _nodes = [];
  List<Map<String, dynamic>> _choices = [];

  Map<String, dynamic>? _currentNode;
  final List<String> _pathTaken = [];

  // Zbierane punkty
  int _accumulatedScore = 0;
  int _finalScore = 0;
  ScenarioResult _result = ScenarioResult.failure;

  // Stoper 30 sekund na decyzję
  static const int _decisionDuration = 30;
  int _timeLeft = _decisionDuration;
  Timer? _timer;

  List<Map<String, dynamic>> _currentChoices = [];

  // Stan asystenta AI
  bool _isLoadingAi = false;
  String? _aiFeedback;
  bool _isSavedInDb = false;

  @override
  void initState() {
    super.initState();
    _loadScenarioData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _timeLeft = _decisionDuration;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 1) {
        setState(() {
          _timeLeft--;
        });
      } else {
        _timer?.cancel();
        _onTimeOut();
      }
    });
  }

  void _onTimeOut() {
    if (!mounted || _isTerminalNode(_currentNode)) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Czas minął! Wahanie doprowadziło do załamania parametrów.'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 2),
      ),
    );

    _pathTaken.add('[CZAS MINĄŁ - BRAK REAKCJI]');

    if (_currentChoices.isNotEmpty) {
      _onChoiceSelected(_currentChoices.first, isTimeout: true);
    }
  }

  Future<void> _loadScenarioData() async {
    try {
      final scenarioId = widget.scenario['id'];

      final nodesResponse = await supabase
          .from('scenario_nodes')
          .select()
          .eq('scenario_id', scenarioId);

      final List<Map<String, dynamic>> nodes = List<Map<String, dynamic>>.from(nodesResponse);

      final nodeIds = nodes.map((n) => n['id']).toList();
      final choicesResponse = await supabase
          .from('scenario_choices')
          .select()
          .filter('node_id', 'in', nodeIds);

      final List<Map<String, dynamic>> choices = List<Map<String, dynamic>>.from(choicesResponse);

      setState(() {
        _nodes = nodes;
        _choices = choices;
        nodes.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
        _currentNode = nodes.isNotEmpty ? nodes.first : null;
        _prepareChoicesForCurrentNode();
        _isLoading = false;
      });

      _startTimer();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Błąd ładowania scenariusza: $e')),
        );
        Navigator.pop(context);
      }
    }
  }

  bool _isTerminalNode(Map<String, dynamic>? node) {
    if (node == null) return false;
    if (node['is_terminal'] == true) return true;
    final outgoing = _choices.where((c) => c['node_id'] == node['id']).toList();
    return outgoing.isEmpty;
  }

  void _prepareChoicesForCurrentNode() {
    if (_currentNode == null) return;

    final choices = _choices
        .where((c) => c['node_id'] == _currentNode!['id'])
        .toList();

    choices.shuffle();
    _currentChoices = choices;
  }

  bool _isOptimalChoice(int? nextNodeId) {
    if (nextNodeId == null) return false;
    final nextNode = _nodes.firstWhere((n) => n['id'] == nextNodeId, orElse: () => {});
    final desc = (nextNode['description'] ?? '').toString().toLowerCase();

    if (desc.contains('rozcinając') ||
        desc.contains('szkło') ||
        desc.contains('wypił łyk') ||
        desc.contains('potknąłeś') ||
        desc.contains('zgon') ||
        desc.contains('śmierć') ||
        desc.contains('zbyt płytkich') ||
        desc.contains('za wysoko') ||
        desc.contains('martwicy') ||
        desc.contains('amputacja')) {
      return false;
    }
    return true;
  }

  void _onChoiceSelected(Map<String, dynamic> choice, {bool isTimeout = false}) {
    _timer?.cancel();

    _pathTaken.add(choice['action_text'] ?? '');
    final nextNodeId = choice['next_node_id'] as int?;

    if (!isTimeout && _isOptimalChoice(nextNodeId)) {
      _accumulatedScore += 5;
    }

    if (nextNodeId == null) {
      _finishScenario();
      return;
    }

    final nextNode = _nodes.firstWhere(
          (node) => node['id'] == nextNodeId,
      orElse: () => _currentNode!,
    );

    setState(() {
      _currentNode = nextNode;
      _prepareChoicesForCurrentNode();
    });

    if (_isTerminalNode(nextNode)) {
      _finishScenario();
    } else {
      _startTimer();
    }
  }

  ScenarioResult _evaluateFinalResult(Map<String, dynamic>? node) {
    if (node == null) return ScenarioResult.failure;
    final desc = (node['description'] ?? '').toString().toLowerCase();

    if (desc.contains('zgon') ||
        desc.contains('śmierć') ||
        desc.contains('nieodwracalnej') ||
        desc.contains('uduszenia') ||
        desc.contains('wykrwawienie')) {
      return ScenarioResult.failure;
    }

    if (desc.contains('powikł') ||
        desc.contains('ciężkim') ||
        desc.contains('oiom') ||
        desc.contains('stół operacyjny') ||
        desc.contains('amputacja') ||
        desc.contains('martwicy')) {
      return ScenarioResult.complications;
    }

    return ScenarioResult.success;
  }

  Future<void> _finishScenario() async {
    _timer?.cancel();

    _result = _evaluateFinalResult(_currentNode);

    if (_result == ScenarioResult.success) {
      _finalScore = _accumulatedScore + 10;
    } else if (_result == ScenarioResult.complications) {
      _finalScore = (_accumulatedScore / 2).round().clamp(5, 12);
    } else {
      _finalScore = 0;
    }

    // Dodanie punktów do profilu
    final user = supabase.auth.currentUser;
    if (user != null && _finalScore > 0) {
      try {
        final profile = await supabase
            .from('profiles')
            .select('total_points')
            .eq('id', user.id)
            .maybeSingle();

        final currentPoints = (profile?['total_points'] as int?) ?? 0;
        await supabase.from('profiles').upsert({
          'id': user.id,
          'total_points': currentPoints + _finalScore,
        });
      } catch (e) {
        debugPrint('Błąd dodawania punktów do profiles: $e');
      }
    }

    // Generujemy raport AI i zapisujemy go do bazy
    _requestAiAnalysisAndSave();
  }

  Future<void> _requestAiAnalysisAndSave() async {
    setState(() => _isLoadingAi = true);

    // 1. Pobieramy całkowicie niezależną analizę od instruktora AI (bez podpowiadania mu wyniku)
    final feedback = await AiInstructorService.generateFeedback(
      scenarioTitle: widget.scenario['title'] ?? 'Symulacja wypadku',
      scenarioDescription: widget.scenario['description'] ?? '',
      pathTaken: _pathTaken, // AI analizuje wyłącznie same decyzje gracza!
    );

    if (!mounted) return;

    setState(() {
      _aiFeedback = feedback;
      _isLoadingAi = false;
    });

    // 2. Zapis próby do bazy z raportem AI
    final user = supabase.auth.currentUser;
    if (user != null) {
      try {
        final bool isSuccess = (_result == ScenarioResult.success);

        await supabase.from('user_scenario_attempts').insert({
          'user_id': user.id,
          'scenario_id': widget.scenario['id'],
          'is_successful': isSuccess,
          'path_taken': _pathTaken,
          'ai_feedback': _aiFeedback,
          'score': _finalScore,
        });

        if (mounted) {
          setState(() {
            _isSavedInDb = true;
          });
        }
        debugPrint('Pomyślnie zapisano próbę scenariusza wraz z obiektywnym ai_feedback!');
      } catch (e) {
        debugPrint('Błąd zapisu do user_scenario_attempts: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Akcja Ratunkowa'),
          backgroundColor: Colors.red.shade800,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_currentNode == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Akcja Ratunkowa'),
          backgroundColor: Colors.red.shade800,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: Text('Brak danych scenariusza.')),
      );
    }

    final isTerminal = _isTerminalNode(_currentNode);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Akcja Ratunkowa',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        backgroundColor: Colors.red.shade800,
        foregroundColor: Colors.white,
        actions: [
          if (!isTerminal)
            Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _timeLeft <= 10 ? Colors.red.shade900 : Colors.black26,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _timeLeft <= 10 ? Colors.white : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer,
                    size: 18,
                    color: _timeLeft <= 10 ? Colors.yellowAccent : Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$_timeLeft s',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _timeLeft <= 10 ? Colors.yellowAccent : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: isTerminal ? _buildFinalView() : _buildGameplayView(),
      ),
    );
  }

  // WIDOK FINAŁOWY: Stały wynik u góry, wielkie przewijalne okno AI w środku, stały przycisk na dole
  Widget _buildFinalView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. KARTA Z WYNIKIEM (GÓRA)
        _buildFinalResultCard(),

        const SizedBox(height: 12),

        // 2. DUŻE, ELASTYCZNE OKNO RAPORTU AI (ZAJMUJE CAŁĄ WOLNĄ PRZESTRZEŃ I PRZEWIJA SIĘ)
        Expanded(
          child: Card(
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nagłówek karty AI
                  Row(
                    children: [
                      Icon(Icons.smart_toy_rounded, color: Colors.blue.shade700, size: 26),
                      const SizedBox(width: 8),
                      Text(
                        'RAPORT INSTRUKTORA AI',
                        style: TextStyle(
                          color: Colors.blue.shade900,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Spacer(),
                      if (_isLoadingAi)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else if (_isSavedInDb)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade100,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check, size: 14, color: Colors.blue.shade800),
                              const SizedBox(width: 4),
                              Text(
                                'Zapisano',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  const Divider(height: 20),

                  // Wnętrze karty z niezależnym, płynnym przewijaniem pionowym dla całego tekstu AI
                  Expanded(
                    child: _isLoadingAi
                        ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text(
                            'Instruktor AI analizuje Twoją akcję ratowniczą...',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Weryfikacja decyzji pod kątem wytycznych ERC',
                            style: TextStyle(fontSize: 12, color: Colors.black45),
                          ),
                        ],
                      ),
                    )
                        : _aiFeedback != null
                        ? Scrollbar(
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.only(right: 6.0),
                        child: MarkdownBody(
                          data: _aiFeedback!,
                          selectable: true,
                          styleSheet: MarkdownStyleSheet(
                            h3: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade900,
                            ),
                            p: const TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: Colors.black87,
                            ),
                            listBullet: TextStyle(
                              color: Colors.blue.shade700,
                              fontSize: 15,
                            ),
                            strong: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    )
                        : Center(
                      child: TextButton.icon(
                        onPressed: _requestAiAnalysisAndSave,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Generuj raport AI ponownie'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),

        // 3. STAŁY PRZYCISK ZAKOŃCZENIA NA SAMYM DOLE EKRANU
        ElevatedButton.icon(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            backgroundColor: _getResultColor(),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 2,
          ),
          icon: const Icon(Icons.arrow_back),
          label: const Text(
            'Zakończ symulację',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  // WIDOK W TRAKCIE ROZGRYWKI (OPIS + WYBORY)
  Widget _buildGameplayView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _timeLeft / _decisionDuration,
            color: _timeLeft <= 10 ? Colors.red : Colors.red.shade700,
            backgroundColor: Colors.grey.shade200,
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 14),
        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red.shade700, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      'STAN POSZKODOWANEGO',
                      style: TextStyle(
                        color: Colors.red.shade800,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _currentNode!['description'] ?? '',
                  style: const TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Twoja decyzja:',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black54),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            itemCount: _currentChoices.length,
            itemBuilder: (context, index) {
              final choice = _currentChoices[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: Colors.white,
                    side: BorderSide(color: Colors.grey.shade300, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => _onChoiceSelected(choice),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.red.shade50,
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          choice['action_text'] ?? '',
                          style: const TextStyle(fontSize: 14, height: 1.4, color: Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _getResultColor() {
    switch (_result) {
      case ScenarioResult.success:
        return Colors.green.shade700;
      case ScenarioResult.complications:
        return Colors.amber.shade800;
      case ScenarioResult.failure:
        return Colors.red.shade800;
    }
  }

  Widget _buildFinalResultCard() {
    IconData icon;
    String title;
    String subtitle;
    Color bgColor;
    Color textColor;

    switch (_result) {
      case ScenarioResult.success:
        icon = Icons.check_circle_rounded;
        title = 'SUKCES';
        subtitle = 'Poszkodowany uratowany!';
        bgColor = Colors.green.shade50;
        textColor = Colors.green.shade900;
        break;
      case ScenarioResult.complications:
        icon = Icons.warning_rounded;
        title = 'POWIKŁANIA';
        subtitle = 'Pacjent przeżył, ale z poważnymi obrażeniami.';
        bgColor = Colors.amber.shade50;
        textColor = Colors.amber.shade900;
        break;
      case ScenarioResult.failure:
        icon = Icons.cancel_rounded;
        title = 'PORAŻKA';
        subtitle = 'Poszkodowany nie przeżył.';
        bgColor = Colors.red.shade50;
        textColor = Colors.red.shade900;
        break;
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: bgColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 20.0),
        child: Column(
          children: [
            Icon(icon, size: 70, color: textColor),
            const SizedBox(height: 12),
            Text(
              title,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: textColor,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor.withOpacity(0.85),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 6, offset: const Offset(0, 2))
                ],
              ),
              child: Text(
                _finalScore > 0 ? '+$_finalScore PKT' : '0 PKT',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _finalScore > 0 ? textColor : Colors.red.shade800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}