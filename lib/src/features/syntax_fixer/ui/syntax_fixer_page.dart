import 'dart:async';
import 'package:flutter/material.dart';
import 'package:monaco_editor/monaco_editor.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/edge_functions.dart';
import '../../../core/coins.dart';   // addCoins(20)

final _supa = Supabase.instance.client;

class SyntaxFixerPage extends StatefulWidget {
  const SyntaxFixerPage({super.key});
  @override
  State<SyntaxFixerPage> createState() => _SyntaxFixerPageState();
}

class _SyntaxFixerPageState extends State<SyntaxFixerPage> {
  final _monaco = MonacoEditorController();
  bool loadingSnippet = true;
  String lang = 'javascript';            // <- SELECCIONABLE
  String title = 'Syntax Fixer';
  String prompt = '';
  String starter = '';
  String solution = '';
  List<String> tests = [];
  int attempts = 0;
  int elapsed = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _loadChallenge();  // solo carga el panel
  }

  @override
  void dispose() { _t?.cancel(); super.dispose(); }

  Future<void> _loadChallenge() async {
    setState(() { loadingSnippet = true; attempts = 0; elapsed = 0; });
    _t?.cancel();
    try {
      final data = await genChallenge({
        'game_type':'syntax_fixer',
        'lang_key': lang,
        'difficulty':'medium',
      });
      title    = (data['title'] ?? 'Syntax Fixer').toString();
      prompt   = (data['prompt'] ?? '').toString();
      starter  = (data['starter_code'] ?? '').toString();
      solution = (data['solution_code'] ?? '').toString();
      tests    = ((data['tests'] as List?) ?? []).map((e)=>e.toString()).toList();

      // prepara Monaco sin recargar la página
      _monaco.initialize(MonacoEditorOptions(
        language: _toMonacoLanguage(lang),
        theme: MonacoTheme.vsDark,
        value: starter,
      ));

      // arranca cronómetro al crear snippet
      _t = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(()=>elapsed++) : null);
    } catch (_) {
      starter = 'function add(a,b){return a+b}'; // fallback
      solution = 'function add(a,b){ return a + b; }';
      tests = ['add(1,2) == 3','add(0,0) == 0'];
      _monaco.initialize(MonacoEditorOptions(
        language: _toMonacoLanguage(lang), theme: MonacoTheme.vsDark, value: starter,
      ));
    } finally {
      if (mounted) setState(()=>loadingSnippet = false);
    }
  }

  MonacoLanguage _toMonacoLanguage(String l){
    switch(l){case 'python':return MonacoLanguage.python;
      case 'sql':return MonacoLanguage.sql; case 'java':return MonacoLanguage.java;
      case 'csharp':return MonacoLanguage.csharp; default:return MonacoLanguage.javascript;}
  }

  Future<void> _runTests() async {
    attempts++;
    final userCode = await _monaco.getText();
    // Aquí podrías enviar a tu Edge una evaluación; de momento comparamos string:
    final ok = userCode.trim() == solution.trim();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? '¡Todos los tests pasaron! ✅' : 'Aún hay errores.'),
    ));
    if (ok) {
      await addCoins(20); // recompensa
      // guardar sesión
      final u = _supa.auth.currentUser;
      if (u != null) {
        await _supa.from('sessions').insert({
          'user_id': u.id,
          'game_type': 'syntax_fixer',
          'lang_key': lang,
          'duration_ms': elapsed * 1000,
          'score': 100,
          'meta': {'attempts': attempts, 'title': title}
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Syntax Fixer'),
        actions: [
          // selector de lenguaje
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: lang,
              onChanged: (v){ if(v==null) return; setState(()=>lang=v); _loadChallenge(); },
              items: const ['javascript','python','sql','java','csharp']
                .map((e)=>DropdownMenuItem(value:e, child: Text(e=='csharp'?'C#':e))).toList(),
            ),
          ),
          const SizedBox(width: 12),
          TextButton.icon(onPressed: _loadChallenge, icon: const Icon(Icons.refresh),
            label: const Text('Nuevo reto')),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Chip(label: Text('Intentos: $attempts')),
              const SizedBox(width: 8),
              Chip(label: Text('Tiempo: ${_fmt(elapsed)}')),
            ]),
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerLeft, child:
              Text(title, style: Theme.of(context).textTheme.titleLarge)),
            if (prompt.isNotEmpty) Align(
              alignment: Alignment.centerLeft,
              child: Text(prompt, style: const TextStyle(color: Colors.white70)),
            ),
            const SizedBox(height: 12),

            // SOLO el recuadro carga (skeleton)
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: loadingSnippet
                    ? _CodeSkeleton(key: const ValueKey('sk'))
                    : ClipRRect(
                        key: const ValueKey('ed'),
                        borderRadius: BorderRadius.circular(10),
                        child: MonacoEditorWidget(controller: _monaco),
                      ),
              ),
            ),
            const SizedBox(height: 12),

            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FilledButton.icon(
                onPressed: _runTests,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Ejecutar tests'),
              ),
            ]),
          ],
        ),
      ),
    );
  }

  String _fmt(int s){final m=(s~/60).toString().padLeft(2,'0');final ss=(s%60).toString().padLeft(2,'0');return '$m:$ss';}
}

class _CodeSkeleton extends StatelessWidget {
  const _CodeSkeleton({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
      child: const Center(child: CircularProgressIndicator()),
    );
  }
}
