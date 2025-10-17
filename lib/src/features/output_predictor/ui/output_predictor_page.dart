import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/design_system.dart';
import '../../../core/edge_functions.dart';

final _supa = Supabase.instance.client;

class OutputPredictorPage extends StatefulWidget {
  const OutputPredictorPage({super.key});
  @override
  State<OutputPredictorPage> createState() => _OutputPredictorPageState();
}

class _OutputPredictorPageState extends State<OutputPredictorPage> {
  String lang = 'javascript';
  String title = '';
  String prompt = '';
  String code = '';
  String expected = '';
  String? answer;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final data = await genChallenge({
        'game_type': 'output_predictor',
        'lang_key': lang,
        'difficulty': 'medium',
      });
      title = (data['title'] ?? 'Output Predictor').toString();
      prompt = (data['prompt'] ?? '¿Qué imprime?').toString();
      code = (data['starter_code'] ?? '').toString();
      expected = (data['solution_code'] ?? '').toString(); // como string de salida esperada
    } catch (_) {
      // Fallback local
      title = 'Coerción JS';
      prompt = '¿Qué imprime?';
      code = 'console.log([] + {});\n';
      expected = '[object Object]\n';
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _submit() async {
    if (answer == null) return;
    final ok = answer!.trim() == expected.trim();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? '¡Correcto!' : 'No coincide con la salida esperada.'),
    ));
    final u = _supa.auth.currentUser;
    if (u != null) {
      try {
        await _supa.from('sessions').insert({
          'user_id': u.id,
          'game_type': 'output_predictor',
          'lang_key': lang,
          'score': ok ? 100 : 0,
          'meta': {'title': title},
        });
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(title: const Text('Output Predictor')),
      body: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: Gap.md, children: [
              Chip(label: Text('Lenguaje: $lang')),
            ]),
            const SizedBox(height: Gap.md),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: Gap.sm),
            Text(prompt, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: Gap.md),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Gap.md),
              decoration: BoxDecoration(
                color: Colors.white10, borderRadius: BorderRadius.circular(R.md),
              ),
              child: Text(code, style: const TextStyle(fontFamily: 'monospace')),
            ),

            const SizedBox(height: Gap.md),
            TextField(
              minLines: 1, maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Tu respuesta (salida exacta)',
                hintText: 'Ej: [object Object]',
              ),
              onChanged: (v) => answer = v,
            ),
            const SizedBox(height: Gap.lg),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check),
              label: const Text('Comprobar'),
            ),
          ],
        ),
      ),
    );
  }
}
