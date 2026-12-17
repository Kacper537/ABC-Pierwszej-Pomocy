import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../logic/scoring.dart';
import '../services/ai_service.dart';
import '../services/database_service.dart';

// Rozgrywka scenariusza. Scenariusz to sieć węzłów (sytuacji) połączonych wyborami:
// gracz zaczyna od pierwszego węzła, każdy wybór prowadzi do następnego, aż do węzła
// końcowego (outcome: success / complications / failure). Na każdą decyzję jest 30 s.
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
  List<Map<String, dynamic>> _currentChoices = [];

  // Przebieg gry: teksty wyborów (dla AI), ich id (do zapisu w bazie) i czy były poprawne
  final List<String> _pathTaken = [];
  final List<int> _choiceIds = [];
  final List<bool> _stepCorrect = [];
  int _errorSteps = 0;
  bool _timedOut = false;

  int _finalScore = 0;
  ScenarioResult _result = ScenarioResult.failure;

  static const int _decisionDuration = 30;
  int _timeLeft = _decisionDuration;
  Timer? _timer;

  bool _isFinishing = false;
  bool _isLoadingAi = false;
  bool _hasAiError = false;
  String? _aiFeedback;
  bool _hasSavedInDb = false; // zapis rozpoczęty (blokuje drugi zapis)
  bool _isSaved = false; // zapis potwierdzony przez bazę
  final ScrollController _aiScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadScenarioData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _aiScrollController.dispose();
    super.dispose();
  }

  // Odlicza czas na decyzję; gdy dojdzie do zera, scenariusz kończy się porażką
  void _startTimer() {
    _timer?.cancel();
    setState(() => _timeLeft = _decisionDuration);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timeLeft > 1) {
        setState(() => _timeLeft--);
      } else {
        _timer?.cancel();
        _onTimeOut();
      }
    });
  }

  void _onTimeOut() {
    if (!mounted || _isFinishing || _isTerminalNode(_currentNode)) return;
    _isFinishing = true;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Czas minął! Zabrakło decyzji w krytycznym momencie.'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 2),
      ),
    );

    _pathTaken.add('[CZAS MINĄŁ - BRAK REAKCJI PRZEZ 30 SEKUND]');
    _stepCorrect.add(false);
    _errorSteps++;
    _timedOut = true;

    // Przechodzimy od razu do końcowego węzła porażki
    final failureNode = _nodes.firstWhere(
      (n) => n['outcome'] == 'failure',
      orElse: () => _currentNode!,
    );

    setState(() {
      _currentNode = failureNode;
      _currentChoices = [];
    });

    _finishScenario();
  }

  Future<void> _loadScenarioData() async {
    try {
      final nodes = await DatabaseService.getScenarioNodes(widget.scenario['id'] as int);
      final choices = await DatabaseService.getChoices(
        nodes.map((n) => n['id'] as int).toList(),
      );

      if (!mounted) return;
      setState(() {
        _nodes = nodes;
        _choices = choices;
        _currentNode = nodes.isNotEmpty ? nodes.first : null;
        _prepareChoicesForCurrentNode();
        _isLoading = false;
      });

      if (_currentNode != null && !_isTerminalNode(_currentNode)) {
        _startTimer();
      }
    } catch (e) {
      debugPrint('Błąd ładowania scenariusza: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się załadować scenariusza. Sprawdź internet.')),
        );
        Navigator.pop(context);
      }
    }
  }

  // Węzeł końcowy = oznaczony jako końcowy albo bez żadnych wyborów
  bool _isTerminalNode(Map<String, dynamic>? node) {
    if (node == null) return false;
    if (node['is_terminal'] == true) return true;
    return !_choices.any((c) => c['node_id'] == node['id']);
  }

  // wybory z aktualnego węzła, tasowane żeby poprawny nie był zawsze w tym samym miejscu
  void _prepareChoicesForCurrentNode() {
    if (_currentNode == null) return;
    _currentChoices = _choices.where((c) => c['node_id'] == _currentNode!['id']).toList()
      ..shuffle();
  }

  void _onChoiceSelected(Map<String, dynamic> choice) {
    if (_isFinishing || _isTerminalNode(_currentNode)) return;
    _timer?.cancel();

    final bool correct = choice['is_optimal'] == true;
    _pathTaken.add(choice['action_text'] ?? '');
    _choiceIds.add(choice['id'] as int);
    _stepCorrect.add(correct);
    if (!correct) _errorSteps++;

    final nextNode = _nodes.firstWhere(
      (node) => node['id'] == choice['next_node_id'],
      orElse: () => _currentNode!,
    );

    final bool reachedEnd = _isTerminalNode(nextNode);
    if (reachedEnd) _isFinishing = true;

    setState(() {
      _currentNode = nextNode;
      _prepareChoicesForCurrentNode();
    });

    if (reachedEnd) {
      _finishScenario();
    } else {
      _startTimer();
    }
  }

  Future<void> _finishScenario() async {
    _timer?.cancel();
    _result = _timedOut ? ScenarioResult.failure : resultFromOutcome(_currentNode?['outcome']);
    _finalScore = scenarioScore(_result, _errorSteps);
    await _requestAiAnalysisAndSave();
  }

  // Prosi AI o raport, a potem zapisuje wynik w bazie (tylko gdy gracz jest zalogowany)
  Future<void> _requestAiAnalysisAndSave() async {
    if (_isLoadingAi || _pathTaken.isEmpty) return;

    if (mounted) {
      setState(() {
        _isLoadingAi = true;
        _hasAiError = false;
      });
    }

    final feedback = await AiService.generateFeedback(
      scenarioTitle: widget.scenario['title'] ?? 'Symulacja wypadku',
      scenarioDescription: widget.scenario['description'] ?? '',
      pathTaken: _pathTaken,
      stepCorrect: _stepCorrect,
      outcome: _outcomeLabel(),
    );

    if (mounted) {
      setState(() {
        _aiFeedback = feedback ??
            '**Nie udało się pobrać analizy AI**\n\nSprawdź połączenie z internetem i spróbuj ponownie.';
        _hasAiError = feedback == null;
        _isLoadingAi = false;
      });
    }

    // zapisujemy tylko raz, żeby ponowienie analizy AI nie dodało punktów drugi raz
    if (_hasSavedInDb || DatabaseService.currentUser == null) return;
    await _saveResult(feedback);
  }

  Future<void> _saveResult(String? feedback) async {
    _hasSavedInDb = true;
    try {
      final savedScore = await DatabaseService.saveScenarioResult(
        scenarioId: widget.scenario['id'] as int,
        choiceIds: _choiceIds,
        timedOut: _timedOut,
        aiFeedback: feedback,
      );
      if (mounted) {
        setState(() {
          _finalScore = savedScore;
          _isSaved = true;
        });
      }
    } catch (e) {
      debugPrint('Błąd zapisu wyniku scenariusza: $e');
      _hasSavedInDb = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Nie udało się zapisać wyniku. Sprawdź połączenie z internetem.'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'PONÓW',
            textColor: Colors.white,
            onPressed: () => _saveResult(feedback),
          ),
        ),
      );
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

  Widget _buildFinalView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFinalResultCard(),
        const SizedBox(height: 12),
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
                      else if (_isSaved)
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
                  Expanded(
                    child: _isLoadingAi || _aiFeedback == null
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
                        : Scrollbar(
                            controller: _aiScrollController,
                            thumbVisibility: true,
                            child: SingleChildScrollView(
                              controller: _aiScrollController,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(right: 6.0),
                              child: Column(
                                children: [
                                  MarkdownBody(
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
                                  if (_hasAiError) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: _requestAiAnalysisAndSave,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Ponów analizę AI'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          )
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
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

  // Jedno zdanie pod napisem wyniku. Celowo ogólne, bo do tego samego wyniku prowadzi
  // wiele różnych ścieżek - konkretne błędy gracza omawia raport AI.
  String _resultSubtitle() {
    switch (_result) {
      case ScenarioResult.success:
        return 'Poszkodowany został uratowany.';
      case ScenarioResult.complications:
        return 'Poszkodowany przeżył, ale z poważnymi konsekwencjami zdrowotnymi.';
      case ScenarioResult.failure:
        return _timedOut
            ? 'Zabrakło decyzji w wyznaczonym czasie. Poszkodowany nie przeżył.'
            : 'Poszkodowany nie przeżył lub doznał nieodwracalnych obrażeń.';
    }
  }

  // Wynik przekazywany do AI, np. "POWIKŁANIA - Poszkodowany przeżył, ale..."
  String _outcomeLabel() {
    const titles = {
      ScenarioResult.success: 'SUKCES',
      ScenarioResult.complications: 'POWIKŁANIA',
      ScenarioResult.failure: 'PORAŻKA',
    };
    return '${titles[_result]} - ${_resultSubtitle()}';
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
    Color bgColor;
    Color textColor;

    switch (_result) {
      case ScenarioResult.success:
        icon = Icons.check_circle_rounded;
        title = 'SUKCES';
        bgColor = Colors.green.shade50;
        textColor = Colors.green.shade900;
        break;
      case ScenarioResult.complications:
        icon = Icons.warning_rounded;
        title = 'POWIKŁANIA';
        bgColor = Colors.amber.shade50;
        textColor = Colors.amber.shade900;
        break;
      case ScenarioResult.failure:
        icon = Icons.cancel_rounded;
        title = 'PORAŻKA';
        bgColor = Colors.red.shade50;
        textColor = Colors.red.shade900;
        break;
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      color: bgColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 20.0),
        child: Column(
          children: [
            Icon(icon, size: 60, color: textColor),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textColor,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _resultSubtitle(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: textColor.withAlpha(215),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(15),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                _finalScore > 0 ? '+$_finalScore PKT' : '0 PKT',
                style: TextStyle(
                  fontSize: 19,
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