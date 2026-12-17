import 'dart:async';
import 'package:flutter/material.dart';
import '../logic/scoring.dart';
import '../services/database_service.dart';

// Rozgrywka quizu: 15 losowych pytań (z kategorii albo ze wszystkich), 30 s na odpowiedź.
// Po odpowiedzi widać poprawną odpowiedź i wyjaśnienie, na końcu wynik zapisuje baza.
class QuizPlayScreen extends StatefulWidget {
  final String? category; // null = quiz mieszany

  const QuizPlayScreen({super.key, this.category});

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _questions = [];
  int _currentIndex = 0;
  int _score = 0;
  final List<int> _answerIds = []; // id wybranych odpowiedzi, poprawność sprawdza baza

  int? _selectedAnswerId;
  bool _hasAnswered = false;
  bool _isFinishing = false;

  static const int _questionCount = 15;
  static const int _questionDuration = 30; // sekundy na odpowiedź
  int _timeLeft = _questionDuration;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadQuizData();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Odlicza czas na pytanie co sekundę; po 30 s pytanie liczy się jako bez odpowiedzi
  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _timeLeft = _questionDuration;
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
    if (_hasAnswered) return;

    setState(() {
      _hasAnswered = true;
      _selectedAnswerId = null;
    });
  }

  Future<void> _loadQuizData() async {
    try {
      final data = await DatabaseService.getQuestions(category: widget.category);
      data.shuffle();
      final selectedQuestions = data.take(_questionCount).toList();

      for (var q in selectedQuestions) {
        if (q['answers'] != null) {
          (q['answers'] as List).shuffle();
        }
      }

      if (!mounted) return;
      setState(() {
        _questions = selectedQuestions;
        _isLoading = false;
      });

      if (_questions.isNotEmpty) {
        _startTimer();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się załadować quizu. Sprawdź połączenie z internetem.')),
        );
        Navigator.pop(context);
      }
    }
  }

  void _onAnswerSelected(Map<String, dynamic> answer) {
    if (_hasAnswered) return;

    _timer?.cancel();
    final bool isCorrect = answer['is_correct'] == true;

    setState(() {
      _selectedAnswerId = answer['id'];
      _answerIds.add(answer['id'] as int);
      _hasAnswered = true;
      if (isCorrect) {
        _score++;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _hasAnswered = false;
        _selectedAnswerId = null;
      });
      _startTimer();
    } else {
      _finishQuiz();
    }
  }

  Future<void> _finishQuiz() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);
    _timer?.cancel();

    bool saveFailed = false;
    if (DatabaseService.currentUser != null) {
      try {
        await DatabaseService.saveQuizResult(_answerIds, _questions.length);
      } catch (e) {
        debugPrint('Błąd zapisu wyniku quizu: $e');
        saveFailed = true;
      }
    }

    if (!mounted) return;
    setState(() => _isFinishing = false);
    if (saveFailed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nie udało się zapisać wyniku (brak połączenia). Punkty nie zostały dodane.'),
          backgroundColor: Colors.red,
        ),
      );
    }
    _showSummaryDialog();
  }

  void _showSummaryDialog() {
    final total = _questions.length;
    final percentage = quizPercent(_score, total);
    final bool isGoodScore = percentage >= 60; // zaliczone od 60%, czyli 9 z 15
    final Color resultColor =
        isGoodScore ? Colors.green.shade700 : Colors.red.shade700;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Column(
          children: [
            const Text('Wynik', textAlign: TextAlign.center),
            if (widget.category != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.category!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black54,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isGoodScore ? Icons.check_circle_outline : Icons.highlight_off,
              size: 64,
              color: resultColor,
            ),
            const SizedBox(height: 16),
            Text(
              '$_score / $total punktów ($percentage%)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: resultColor,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Zakończ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: resultColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _isLoading = true;
                _currentIndex = 0;
                _score = 0;
                _answerIds.clear();
                _hasAnswered = false;
                _selectedAnswerId = null;
              });
              _loadQuizData();
            },
            child: const Text('Zagraj jeszcze raz'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.category ?? 'Quiz')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.category ?? 'Quiz')),
        body: const Center(child: Text('Brak pytań w wybranej kategorii.')),
      );
    }

    final currentQuestion = _questions[_currentIndex];
    final List<dynamic> answers = (currentQuestion['answers'] as List? ?? []);

    return Scaffold(
      appBar: AppBar(
        title: Text('Pytanie ${_currentIndex + 1} z ${_questions.length}'),
        backgroundColor: Colors.red.shade700,
        foregroundColor: Colors.white,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.timer, size: 18, color: Colors.white),
                const SizedBox(width: 4),
                Text(
                  '$_timeLeft s',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: _timeLeft / _questionDuration,
              color: Colors.red.shade700,
              backgroundColor: Colors.grey.shade200,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(_currentIndex),
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentQuestion['category'] ?? 'Pytanie',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              currentQuestion['question_text'] ?? '',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...answers.map<Widget>((ans) {
                      final isSelected = ans['id'] == _selectedAnswerId;
                      final isCorrect = ans['is_correct'] == true;

                      Color btnColor = Colors.white;
                      Color borderColor = Colors.grey.shade300;

                      if (_hasAnswered) {
                        if (isCorrect) {
                          btnColor = Colors.green.shade50;
                          borderColor = Colors.green;
                        } else if (isSelected && !isCorrect) {
                          btnColor = Colors.red.shade50;
                          borderColor = Colors.red;
                        }
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: btnColor,
                            side: BorderSide(
                              color: borderColor,
                              width: isSelected ? 2 : 1,
                            ),
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.centerLeft,
                          ),
                          onPressed: () => _onAnswerSelected(ans),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ans['answer_text'] ?? '',
                                  style: TextStyle(
                                    color: Colors.black87,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                              if (_hasAnswered && isCorrect)
                                const Icon(Icons.check_circle, color: Colors.green),
                              if (_hasAnswered && isSelected && !isCorrect)
                                const Icon(Icons.cancel, color: Colors.red),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (_hasAnswered &&
                        (currentQuestion['explanation'] ?? '')
                            .toString()
                            .trim()
                            .isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Card(
                        color: Colors.blue.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.info_outline,
                                color: Colors.blue,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  currentQuestion['explanation'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.4,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_hasAnswered) ...[
              const SizedBox(height: 10),
              SafeArea(
                top: false,
                child: ElevatedButton(
                  onPressed: _isFinishing ? null : _nextQuestion,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _currentIndex < _questions.length - 1
                        ? 'Następne pytanie'
                        : 'Zobacz wynik',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}