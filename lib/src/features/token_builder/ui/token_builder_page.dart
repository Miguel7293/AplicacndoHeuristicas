import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/design_system.dart';
import '../../../core/edge_functions.dart';

final _supa = Supabase.instance.client;

class TokenBuilderPage extends StatefulWidget {
  const TokenBuilderPage({super.key});
  @override
  State<TokenBuilderPage> createState() => _TokenBuilderPageState();
}

class _TokenBuilderPageState extends State<TokenBuilderPage> {
  // ---------- Config / IA ----------
  String lang = 'javascript'; // selector
  String title = '';
  String prompt = '';
  List<String> target = [];       // orden correcto
  List<String> distractors = [];  // piezas extra
  List<String> hints = [];
  bool loading = true;

  // ---------- Estado de juego ----------
  List<String> pool = [];     // piezas disponibles
  List<String> placed = [];   // piezas colocadas (mismo orden que slots)
  int elapsedSeconds = 0;
  Timer? _timer;
  bool started = false;       // inicia cronómetro en primer drag
  bool solved = false;

  // ---------- Perfil / Monedas ----------
  int coins = 0;
  final int hintCost = 5;
  final int rewardCoins = 20;

  @override
  void initState() {
    super.initState();
    _loadProfileCoins();
    _loadFromAI();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ---------- Monedas ----------
  Future<void> _loadProfileCoins() async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final p = await _supa.from('profiles').select('coins').eq('id', uid).maybeSingle();
      if (!mounted) return;
      setState(() => coins = (p?['coins'] as int?) ?? 100);
    } catch (_) {
      // si falla, deja el valor local
    }
  }

  Future<void> _addCoins(int amount) async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return;
    // Optimista: sube UI primero
    setState(() => coins += amount);
    try {
      await _supa.from('profiles').update({'coins': coins}).eq('id', uid);
    } catch (_) {
      // en caso de error, vuelve a traer
      _loadProfileCoins();
    }
  }

  Future<void> _spendCoins(int amount) async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => coins -= amount);
    try {
      await _supa.from('profiles').update({'coins': coins}).eq('id', uid);
    } catch (_) {
      _loadProfileCoins();
    }
  }

  // ---------- Tiempo ----------
  void _startTimerOnce() {
    if (started) return;
    started = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => elapsedSeconds++);
    });
  }

  String _fmtTime(int s) {
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  // ---------- Carga IA ----------
  Future<void> _loadFromAI() async {
    setState(() {
      loading = true;
      started = false;
      elapsedSeconds = 0;
      solved = false;
      placed = [];
      pool = [];
    });
    _timer?.cancel();

    try {
      final data = await genChallenge({
        'game_type': 'token_builder',
        'lang_key': lang,
        'difficulty': 'medium',
      });

      title       = (data['title']  ?? 'Token Builder').toString();
      prompt      = (data['prompt'] ?? 'Construye la sentencia con los tokens.').toString();
      target      = ((data['target_tokens'] as List?) ?? []).map((e) => e.toString()).toList();
      distractors = ((data['distractors']   as List?) ?? []).map((e) => e.toString()).toList();
      hints       = ((data['hints']   as List?) ?? []).map((e) => e.toString()).toList();

      pool = [...target, ...distractors]..shuffle();
      placed = [];
    } catch (_) {
      // Fallback local (JS for clásico)
      title  = 'For clásico';
      prompt = 'Arma el for que imprime 0..4';
      target = ['for','(','let i','=','0',';','i','<','5',';','i++',')','{','console.log(i);','}'];
      distractors = ['var',':','<=','10','print','[',']'];
      hints = [
        'Recuerda el ";" entre inicialización, condición e incremento.',
        'La condición es i < 5.'
      ];
      pool = [...target, ...distractors]..shuffle();
      placed = [];
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ---------- Juego ----------
  /// Quita un token del pool (una sola ocurrencia)
  bool _takeFromPool(String token) {
    final idx = pool.indexOf(token);
    if (idx == -1) return false;
    pool.removeAt(idx);
    return true;
  }

  /// Devuelve un token al pool (al final)
  void _returnToPool(String token) {
    pool.add(token);
  }

  /// Inserta/Reemplaza en posición i de placed con token (devuelve reemplazado si lo hubo)
  String? _placeAt(int i, String token) {
    String? replaced;
    if (i < placed.length) {
      replaced = placed[i];
      placed[i] = token;
    } else {
      while (placed.length < i) placed.add('…');
      placed.add(token);
    }
    return replaced;
  }

  /// Verifica solución exacta
  bool _isSolved() {
    if (placed.length != target.length) return false;
    for (int i = 0; i < target.length; i++) {
      if (placed[i] != target[i]) return false;
    }
    return true;
  }

Future<void> _saveSession({required bool ok}) async {
  final u = _supa.auth.currentUser;
  if (u == null) return;

  final durationMs = elapsedSeconds * 1000;

  try {
    // Guarda la sesión
    await _supa.from('sessions').insert({
      'user_id': u.id,
      'game_type': 'token_builder',
      'lang_key': lang,
      'score': durationMs,          // ⟵ puntaje = tiempo
      'duration_ms': durationMs,
      'meta': {'title': title, 'tokens': target.length},
    });

    // Leaderboard: mejor tiempo
    await _supa.from('leaderboard').upsert({
      'user_id': u.id,
      'game_type': 'token_builder',
      'lang_key': lang,
      'best_time_ms': durationMs,   // ⟵ columna nueva
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id,game_type,lang_key');
  } catch (_) {}
}


  Future<void> _onVerify() async {
    final ok = _isSolved();
    if (ok) {
      setState(() => solved = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Correcto! ✅')),
      );
      await _addCoins(rewardCoins); // recompensa +20
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aún no coincide.')),
      );
    }
    await _saveSession(ok: ok);
  }

  Future<void> _useHint() async {
    // Si no quedan hints, sugiere el siguiente token correcto
    if (hints.isEmpty && placed.length < target.length) {
      final correctToken = target[placed.length];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pista: el siguiente token se parece a "$correctToken"')),
      );
      return;
    }

    if (coins < hintCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Monedas insuficientes. Necesitas $hintCost. Tienes $coins.')),
      );
      return;
    }

    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return;

    final hint = hints.isNotEmpty
        ? hints.removeAt(0)
        : 'Observa la sintaxis típica del lenguaje.';

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pista: $hint')));
    await _spendCoins(hintCost); // descuenta y persiste
    if (mounted) setState(() {});
  }

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Token Builder')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Token Builder'),
        actions: [
          // Selector de lenguaje
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: lang,
              onChanged: (v) {
                if (v == null) return;
                setState(() => lang = v);
                _loadFromAI(); // solo recarga el reto
              },
              items: const ['javascript','python','sql','java','csharp']
                  .map((e) => DropdownMenuItem(
                        value: e,
                        child: Text(e == 'csharp' ? 'C#' : e),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(width: Gap.md),
          Chip(label: Text('Tiempo: ${_fmtTime(elapsedSeconds)}')),
          const SizedBox(width: Gap.sm),
          Chip(
            avatar: const Icon(Icons.monetization_on, size: 18),
            label: Text('$coins'),
          ),
          const SizedBox(width: Gap.md),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: Gap.md, runSpacing: Gap.xs, children: [
              Chip(label: Text('Lenguaje: ${lang == 'csharp' ? 'C#' : lang}')),
              Chip(label: Text(solved ? 'Estado: ✅' : 'Estado: en curso')),
            ]),
            const SizedBox(height: Gap.md),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (prompt.isNotEmpty) ...[
              const SizedBox(height: Gap.xs),
              Text(prompt, style: const TextStyle(color: Colors.white70)),
            ],
            const SizedBox(height: Gap.lg),

            // Zona objetivo (slots)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Gap.md),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(R.lg),
              ),
              child: Wrap(
                spacing: Gap.sm,
                runSpacing: Gap.sm,
                children: [
                  for (int i = 0; i < target.length; i++)
                    _Slot(
                      index: i,
                      token: i < placed.length ? placed[i] : null,
                      onRemove: (tok) {
                        // quitar una pieza ya puesta
                        setState(() {
                          if (i < placed.length && placed[i] == tok) {
                            placed[i] = '…';
                            _returnToPool(tok);
                          }
                        });
                      },
                      onAccept: (tok) {
                        _startTimerOnce();
                        setState(() {
                          if (_takeFromPool(tok)) {
                            final replaced = _placeAt(i, tok);
                            if (replaced != null && replaced != '…') {
                              _returnToPool(replaced);
                            }
                          }
                        });
                      },
                    ),
                ],
              ),
            ),

            const SizedBox(height: Gap.lg),

            // Pool de piezas
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: Gap.sm,
                  runSpacing: Gap.sm,
                  children: [
                    for (final t in pool)
                      _HoverToken(
                        label: t,
                        onDragStarted: _startTimerOnce,
                        data: t,
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: Gap.md),

            // Acciones
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green, // "Verificar" en verde
                  ),
                  onPressed: _onVerify,
                  icon: const Icon(Icons.check),
                  label: const Text('Verificar'),
                ),
                const SizedBox(width: Gap.sm),
                OutlinedButton.icon(
                  onPressed: _useHint,
                  icon: const Icon(Icons.lightbulb),
                  label: Text('Pista (-$hintCost)'),
                ),
                const SizedBox(width: Gap.sm),
                TextButton.icon(
                  onPressed: _loadFromAI,
                  icon: const Icon(Icons.shuffle),
                  label: const Text('Nuevo reto IA'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/* ──────────────────────── Widgets internos ─────────────────────── */

class _Slot extends StatelessWidget {
  const _Slot({
    required this.index,
    required this.token,
    required this.onAccept,
    required this.onRemove,
  });

  final int index;
  final String? token;
  final void Function(String token) onAccept;
  final void Function(String token) onRemove;

  @override
  Widget build(BuildContext context) {
    final has = token != null && token != '…';
    return DragTarget<String>(
      onWillAccept: (_) => true,
      onAccept: onAccept,
      builder: (context, candidate, rejected) {
        final highlight = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: has
                ? Colors.green.withOpacity(.18)
                : (highlight ? Colors.blue.withOpacity(.12) : Colors.white12),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: highlight ? Colors.blueAccent : Colors.transparent,
            ),
          ),
          child: has
              ? InkWell(
                  onTap: () => onRemove(token!),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(token!, style: const TextStyle(fontFamily: 'monospace')),
                      const SizedBox(width: 8),
                      const Icon(Icons.close, size: 16),
                    ],
                  ),
                )
              : Text('…', style: TextStyle(color: Colors.white.withOpacity(.5))),
        );
      },
    );
  }
}

class _HoverToken extends StatefulWidget {
  const _HoverToken({
    required this.label,
    required this.data,
    required this.onDragStarted,
  });

  final String label;
  final String data;
  final VoidCallback onDragStarted;

  @override
  State<_HoverToken> createState() => _HoverTokenState();
}

class _HoverTokenState extends State<_HoverToken> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
transform: _hover 
    ? (Matrix4.identity()..scale(1.06)) // ¡Encerrar la expresión en paréntesis!
    : Matrix4.identity(),      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(24),
        boxShadow: _hover
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(.25),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                )
              ]
            : const [],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(widget.label, style: const TextStyle(fontFamily: 'monospace')),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.grab,
      child: Draggable<String>(
        data: widget.data,
        onDragStarted: widget.onDragStarted,
        feedback: Material(type: MaterialType.transparency, child: chip),
        childWhenDragging: Opacity(opacity: 0.35, child: chip),
        child: chip,
      ),
    );
  }
}
