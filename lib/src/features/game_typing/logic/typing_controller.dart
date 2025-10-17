import 'dart:async';
import 'package:flutter/material.dart';

/// Controla el juego: palabras, vidas, puntaje, tiempo y métricas.
/// Heurísticas: (1) feedback, (3) pausa, (5) prevención (foco/input),
/// (7) atajos, (8) minimalismo (estado único y claro).
class TypingController extends ChangeNotifier {
  final List<String> _pool;
  final int durationSec;
  final bool ignoreAccents;
  final int initLives;

  TypingController({
    required List<String> wordPool,
    this.durationSec = 60,
    this.ignoreAccents = false,
    this.initLives = 3,
  }) : _pool = List.of(wordPool)..shuffle() {
    _nextTarget();
  }

  // Estado
  String target = '';
  String typed = '';
  int score = 0;
  int lives = 3;
  int streak = 0;
  int totalTyped = 0;
  int totalCorrectChars = 0;
  bool paused = false;
  bool finished = false;

  late DateTime _start;
  int _elapsed = 0; // segundos
  Timer? _timer;

  int get left => durationSec - _elapsed;
  double get accuracy => totalTyped == 0 ? 100 : (100 * totalCorrectChars / totalTyped);
  double get wpm => _elapsed == 0 ? 0 : (totalCorrectChars / 5) / (_elapsed / 60);

  void start() {
    lives = initLives;
    _start = DateTime.now();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!paused && !finished) {
        _elapsed = DateTime.now().difference(_start).inSeconds;
        if (_elapsed >= durationSec) _end();
        notifyListeners();
      }
    });
  }

  void togglePause() {
    if (finished) return;
    paused = !paused;
    notifyListeners();
  }

  void onTextChanged(String value) {
    if (paused || finished) return;
    typed = value;
    // Métricas por carácter
    totalTyped = totalTyped + 1;
    if (_safeChar(value.isEmpty ? '' : value.characters.last) ==
        _safeChar(target.characters.elementAt(value.length - 1))) {
      totalCorrectChars++;
    }
    notifyListeners();
  }

  void submit() {
    if (paused || finished) return;
    final normalizedTyped = _safe(target.length == typed.length ? typed : typed.trim());
    final normalizedTarget = _safe(target);

    if (normalizedTyped == normalizedTarget) {
      score += 10;
      streak += 1;
      _nextTarget();
    } else {
      lives -= 1;
      streak = 0;
      if (lives <= 0) _end();
    }
    typed = '';
    notifyListeners();
  }

  void _end() {
    finished = true;
    _timer?.cancel();
    notifyListeners();
  }

  void _nextTarget() {
    target = _pool.removeAt(0);
    if (_pool.isEmpty) {
      // reinyecta y mezcla para no quedarnos sin palabras
      _pool.addAll(sampleWords);
      _pool.shuffle();
    }
  }

  String _safe(String s) => ignoreAccents ? _stripAccents(s).toLowerCase() : s;
  String _safeChar(String s) => ignoreAccents ? _stripAccents(s) : s;

  String _stripAccents(String s) {
    // Simplificación para español/inglés
    return s
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('Á', 'A')
        .replaceAll('É', 'E')
        .replaceAll('Í', 'I')
        .replaceAll('Ó', 'O')
        .replaceAll('Ú', 'U')
        .replaceAll('ñ', 'n')
        .replaceAll('Ñ', 'N');
  }
}

/// Un conjunto simple de palabras/fragmentos de código (puedes reemplazar por Supabase).
final sampleWords = <String>[
  'for(i=0;i<n;i++)',
  'console.log("Hola")',
  'print(len(x))',
  'SELECT * FROM users;',
  'if(x==y){return;}', 'let total=0;', 'def suma(a,b):', 'x = y + z',
  'function main(){ }', 'while True:', 'map(lambda x:x+1, X)'
];
