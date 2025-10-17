import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:monaco_editor/monaco_editor.dart';

import '../../../core/edge_functions.dart';
import '../../../core/design_system.dart';

final _supa = Supabase.instance.client;

/// UI afinada:
///  - Texto: renderer tipo monkeytype usando RichText en una sola línea/bloque.
///  - Código: editor Monaco (VSCode) con atajos (Tab, Ctrl+/, Ctrl+C/V, indentación).
///  - Selector centrado (showDialog).
class TypingPage extends StatefulWidget {
  const TypingPage({super.key});
  @override
  State<TypingPage> createState() => _TypingPageState();
}

class _TypingPageState extends State<TypingPage> {
  bool _askedSetup = false; // evita abrir el modal más de una vez

  final _monacoCtrl = MonacoEditorController(); // controlador del editor
  String _codeValue = '';    


  // Config
  String mode = 'text'; // text | code
  String difficulty = 'easy'; // easy | medium | hard
  String langKey = 'es'; // en code: javascript | python | sql | java | csharp

  // Reto
  String title = '';
  String prompt = '';
  String target = '';

  String _monacoLangFor(String key) {
  switch (key) {
    case 'javascript': return 'javascript';
    case 'python':     return 'python';
    case 'sql':        return 'sql';
    case 'java':       return 'java';
    case 'csharp':     return 'csharp'; // Monaco usa 'csharp'
    default:           return 'plaintext';
  }
}

MonacoLanguage _toMonacoLanguage(String lang) {
  switch (lang) {
    case 'javascript': return MonacoLanguage.javascript;
    case 'python':     return MonacoLanguage.python;
    case 'sql':        return MonacoLanguage.sql;
    case 'java':       return MonacoLanguage.java;
    case 'csharp':     return MonacoLanguage.csharp;
    default:           return MonacoLanguage.plaintext;
  }
}

  // Juego común
  Timer? _timer;
  int elapsedSeconds = 0;
  DateTime? startedAt;
  int seconds = 60;
  int lives = 3;

  // ---- Texto ---
  final _textCtrl = TextEditingController();
  final _textFocus = FocusNode();
  int _typed = 0;
  int _correct = 0;


  // ---- Código (Monaco) ---

  late final MonacoEditorController _monaco;

  bool loading = true;

  @override
  void initState() {
    super.initState();
    final monacoLang = _monacoLangFor(langKey); // ver helper de abajo

      // Configura idioma/tema/valor inicial
  _monacoCtrl.initialize(
    MonacoEditorOptions(
      language: _toMonacoLanguage(monacoLang),
      theme: MonacoTheme.vsDark,
      value: _codeValue, // suele iniciar vacío
    ),
  );

  // Escucha cambios de texto (equivalente a onChanged)
  _monacoCtrl.onTextChanged((String v) {
    _codeValue = v;

    // progreso = prefijo correcto contra target
    final text = v;
    int m = 0;
    final lim = text.length < target.length ? text.length : target.length;
    for (; m < lim; m++) {
      if (text.codeUnitAt(m) != target.codeUnitAt(m)) break;
    }
    _typed = text.length;
    _correct = m;

    setState(() {});
    if (_correct >= target.length) {
      _timer?.cancel();
      _finishGame('completed');
    }
  });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_askedSetup) {
      _askedSetup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openSetupDialog();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _textCtrl.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  /* --------------------- SETUP / CARGA ---------------------- */

  Future<void> _openSetupDialog() async {
    final res = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TypingSetupDialog(
        initialMode: mode,
        initialLang: langKey,
        initialDifficulty: difficulty,
      ),
    );
    if (!mounted) return;
    if (res == null) {
      context.pop();
      return;
    }

    setState(() {
      mode = res['mode'] ?? 'text';
      langKey = res['lang'] ?? (mode == 'code' ? 'javascript' : 'es');
      difficulty = res['difficulty'] ?? 'easy';
    });

    await _loadChallenge();
    if (!mounted) return;
    _prepareGame();
  }

  Future<void> _loadChallenge() async {
    setState(() => loading = true);
    try {
      final data = await genChallenge({
        'game_type': 'typing',
        'typing_mode': mode,
        'lang_key': langKey,
        'difficulty': difficulty,
      });

      title = (data['title'] as String?)?.trim() ?? 'Typing';
      prompt = (data['prompt'] as String?)?.trim() ?? '';
      target = (mode == 'text')
          ? ((data['text'] as String?) ?? '')
          : ((data['starter_code'] as String?) ?? '');
      target = target.replaceAll('\r\n', '\n').trim();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Modo offline: $e')),
      );
      // Fallback minimo
      if (mode == 'text') {
        target =
            'La práctica constante mejora la precisión. Mantén un ritmo cómodo y evita mirar el teclado.';
      } else {
        target = 'function sum(a, b) {\n  return a + b;\n}\nconsole.log(sum(2,3));';
      }
      title = 'Reto local';
      prompt = 'Entrenamiento sin IA.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _prepareGame() {
    _timer?.cancel();
    setState(() {
      elapsedSeconds = 0;
      lives = 3;
      startedAt = DateTime.now();
      _typed = 0;
      _correct = 0;
      _textCtrl.text = '';
    });

    if (mode == 'code') {
      _codeValue = '';
      _monacoCtrl.setText(_codeValue);
      WidgetsBinding.instance.addPostFrameCallback((_) => _monacoCtrl);
    } else {
      if (!_textFocus.hasFocus) {
        FocusScope.of(context).requestFocus(_textFocus);
      }
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => elapsedSeconds++);
    });
  }

  /* ------------------- MÉTRICAS / LÓGICA -------------------- */

  // Texto (monkeytype): computa tramos correcto/incorrecto
  _Segments _segmentsFor(String input, String goal) {
    int match = 0;
    final lim = input.length < goal.length ? input.length : goal.length;
    for (; match < lim; match++) {
      if (input[match] != goal[match]) break;
    }
    final wrongLen = (input.length - match).clamp(0, goal.length - match);
    return _Segments(
      correct: goal.substring(0, match),
      wrong: goal.substring(match, match + wrongLen),
      upcoming: goal.substring(match + wrongLen),
    );
  }

  void _onTextChanged(String input) {
    final seg = _segmentsFor(input, target);
    setState(() {
      _typed = input.length;
      _correct = seg.correct.length;
      if (seg.wrong.isNotEmpty) {
        // Penaliza al entrar en tramo incorrecto
        lives = (lives > 0) ? lives - 1 : 0;
        if (lives == 0) {
          _timer?.cancel();
          _finishGame('lives');
          return;
        }
      }
    });
    if (_correct >= target.length) {
      _timer?.cancel();
      _finishGame('completed');
    }
  }

  double get _elapsedMinutes {
    if (startedAt == null) return 1 / 60.0;
    final delta = DateTime.now().difference(startedAt!).inMilliseconds;
    return (delta / 1000.0) / 60.0;
    // evita división entre cero
  }

  double get _wpm {
    final words = _correct / 5.0;
    final mins = _elapsedMinutes.clamp(0.01, 999.0);
    return words / mins;
  }

  double get _accuracy {
    if (_typed == 0) return 1.0;
    return _correct / _typed;
  }

  double get _progress {
    if (target.isEmpty) return 0;
    return _correct / target.length;
  }

  /* ------------------- FIN / PERSISTENCIA ------------------- */

  Future<void> _finishGame(String reason) async {
    final user = _supa.auth.currentUser;
    if (user == null) return;

    final now = DateTime.now();
    final started = startedAt ?? now;
    final durationMs = now.difference(started).inMilliseconds;

    final payload = {
      'user_id': user.id,
      'game_type': 'type_racer',
      'lang_key': mode == 'code' ? langKey : 'typing',
      'started_at': started.toIso8601String(),
      'finished_at': now.toIso8601String(),
      'score': _correct,
      'wpm': _wpm,
      'accuracy': _accuracy,
      'duration_ms': durationMs,
      'meta': {'reason': reason, 'difficulty': difficulty, 'mode': mode, 'len': target.length},
    };

    try {
      await _supa.from('sessions').insert(payload);
      await _supa.from('leaderboard').upsert({
        'user_id': user.id,
        'game_type': 'type_racer',
        'lang_key': mode == 'code' ? langKey : 'typing',
        'best_score': _correct,
        'best_wpm': _wpm,
        'updated_at': now.toIso8601String(),
      }, onConflict: 'user_id,game_type,lang_key');
    } catch (_) {}

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Resultado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('WPM: ${_wpm.toStringAsFixed(1)}'),
            Text('Precisión: ${(_accuracy * 100).toStringAsFixed(0)}%'),
            Text('Puntaje: $_correct'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => context.pop(), child: const Text('Cerrar')),
          FilledButton(onPressed: () { context.pop(); _prepareGame(); }, child: const Text('Reintentar')),
        ],
      ),
    );
  }

  /* ----------------------------- UI ------------------------- */

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCode = mode == 'code';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Code Type Racer'),
        actions: [
          IconButton(
            onPressed: loading ? null : _openSetupDialog,
            icon: const Icon(Icons.tune),
            tooltip: 'Configurar reto',
          ),
          IconButton(
            onPressed: () => context.push('/help'),
            icon: const Icon(Icons.help_outline),
            tooltip: 'Ayuda',
          ),
        ],
      ),
      body: loading
          ? const _TypingSkeleton()
          : Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // HUD minimalista
                  Wrap(
                    spacing: Gap.md, runSpacing: Gap.xs, alignment: WrapAlignment.center,
                    children: [
                      Chip(label: Text(isCode ? 'Código (${_displayLang(langKey)})' : 'Texto (ES)')),
                      Chip(label: Text('Dif.: ${difficulty.toUpperCase()}')),
                      Chip(label: Text('Tiempo: $seconds s')),
                      Chip(label: Text('WPM: ${_wpm.toStringAsFixed(1)}')),
                      Chip(label: Text('Precisión: ${(_accuracy * 100).toStringAsFixed(0)}%')),
                      Chip(avatar: const Icon(Icons.favorite, size: 18), label: Text('$lives')),
                    ],
                  ),
                  const SizedBox(height: Gap.md),

                  Text(title, style: theme.textTheme.titleLarge),
                  if (prompt.isNotEmpty) ...[
                    const SizedBox(height: Gap.xs),
                    Text(prompt, style: const TextStyle(color: Colors.white70)),
                  ],
                  const SizedBox(height: Gap.md),

                  LinearProgressIndicator(value: _progress.clamp(0, 1), minHeight: 6),
                  const SizedBox(height: Gap.lg),

                  // Área principal
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(Gap.lg),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(.25),
                        borderRadius: BorderRadius.circular(R.lg),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: isCode ? _buildCodeArea() : _buildMonkeyTypeArea(theme),
                    ),
                  ),

                  const SizedBox(height: Gap.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: loading ? null : _prepareGame,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Reiniciar'),
                      ),
                      const SizedBox(width: Gap.sm),
                      TextButton.icon(
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Volver'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  // ----- Texto: monkeytype-like renderer -----
Widget _buildMonkeyTypeArea(ThemeData theme) {
  final input = _textCtrl.text;
  final seg = _segmentsFor(input, target);

  final styleBase = theme.textTheme.headlineSmall!.copyWith(
    height: 1.6,
    fontFamily: 'monospace',
    color: Colors.white70,
  );
  final correctStyle = styleBase.copyWith(color: Colors.white);
  final wrongStyle   = styleBase.copyWith(color: Colors.redAccent);

  return GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => _textFocus.requestFocus(), // 👈 tap en cualquier lado = foco
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Visualización estilo monkeytype
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: RichText(
              text: TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: seg.correct,  style: correctStyle),
                  TextSpan(text: seg.wrong,    style: wrongStyle),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: SizedBox(
                      width: 2, height: 28,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Colors.amberAccent),
                      ),
                    ),
                  ),
                  TextSpan(text: seg.upcoming, style: styleBase),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.md),

        // TextField “oculto” pero enfocable y confiable en web
        SizedBox(
          height: 1, // caret real queda fuera de vista
          child: TextField(
            controller: _textCtrl,
            focusNode: _textFocus,
            onChanged: _onTextChanged,
            autofocus: true,
            maxLines: 1,
            enableInteractiveSelection: false,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.none,
            decoration: const InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            style: const TextStyle(
              fontSize: 1,
              color: Colors.transparent, // invisible
              height: 1,
            ),
            cursorColor: Colors.amberAccent,
          ),
        ),

        const SizedBox(height: Gap.xs),
        const Text('Tip: haz clic en el área si el teclado no responde.'),
      ],
    ),
  );
}

  // ----- Código: editor Monaco como VSCode -----
Widget _buildCodeArea() {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Snippet meta (objetivo a tipear)
      Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white10,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          target,
          style: const TextStyle(fontFamily: 'monospace'),
        ),
      ),

      // Monaco (VSCode-like)
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: MonacoEditorWidget(
            controller: _monacoCtrl, // <- único parámetro requerido
          ),
        ),
      ),
    ],
  );
}


}

/* -------------------------- SETUP DIALOG --------------------------- */

class _TypingSetupDialog extends StatefulWidget {
  const _TypingSetupDialog({
    required this.initialMode,
    required this.initialLang,
    required this.initialDifficulty,
  });

  final String initialMode;
  final String initialLang;
  final String initialDifficulty;

  @override
  State<_TypingSetupDialog> createState() => _TypingSetupDialogState();
}

class _TypingSetupDialogState extends State<_TypingSetupDialog> {
  late String mode;
  late String lang;
  late String difficulty;

  @override
  void initState() {
    super.initState();
    mode = widget.initialMode;
    lang = widget.initialLang;
    difficulty = widget.initialDifficulty;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Configurar partida'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Modo
          Row(children: [
            const Text('Modo:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: Gap.md),
            ChoiceChip(
              label: const Text('Texto (ES)'),
              selected: mode == 'text',
              onSelected: (_) => setState(() { mode = 'text'; lang = 'es'; }),
            ),
            const SizedBox(width: Gap.sm),
            ChoiceChip(
              label: const Text('Código'),
              selected: mode == 'code',
              onSelected: (_) => setState(() { mode = 'code'; if (lang=='es') lang='javascript'; }),
            ),
          ]),
          const SizedBox(height: Gap.md),

          if (mode == 'code') Row(children: [
            const Text('Lenguaje:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: Gap.md),
            Wrap(spacing: Gap.sm, children: [
              for (final l in ['javascript','python','sql','java','csharp'])
                ChoiceChip(
                  label: Text(_displayLang(l)),
                  selected: lang == l,
                  onSelected: (_) => setState(() => lang = l),
                ),
            ]),
          ]),
          const SizedBox(height: Gap.md),

          Row(children: [
            const Text('Dificultad:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: Gap.md),
            Wrap(spacing: Gap.sm, children: [
              for (final d in ['easy','medium','hard'])
                ChoiceChip(
                  label: Text(d),
                  selected: difficulty == d,
                  onSelected: (_) => setState(() => difficulty = d),
                ),
            ]),
          ]),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, {
            'mode': mode,
            'lang': lang,
            'difficulty': difficulty,
          }),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Comenzar'),
        ),
      ],
    );
  }
}

/* --------------------------- Helpers --------------------------- */

class _Segments {
  final String correct, wrong, upcoming;
  _Segments({required this.correct, required this.wrong, required this.upcoming});
}

String _displayLang(String key) {
  switch (key) {
    case 'csharp': return 'C#';
    default: return key;
  }
}

String _monacoLangFor(String key) {
  switch (key) {
    case 'javascript': return 'javascript';
    case 'python': return 'python';
    case 'sql': return 'sql';
    case 'java': return 'java';
    case 'csharp': return 'csharp'; // Monaco usa 'csharp'
    default: return 'plaintext';
  }
}

String _monacoExtFor(String key) {
  switch (key) {
    case 'javascript': return 'js';
    case 'python': return 'py';
    case 'sql': return 'sql';
    case 'java': return 'java';
    case 'csharp': return 'cs';
    default: return 'txt';
  }
}

/* --------------------------- Skeleton --------------------------- */

class _TypingSkeleton extends StatelessWidget {
  const _TypingSkeleton();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: const [
        CircularProgressIndicator(),
        SizedBox(height: 12),
        Text('Preparando el reto…'),
      ]),
    );
  }
}
