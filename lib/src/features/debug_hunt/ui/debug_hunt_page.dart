import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/edge_functions.dart';
import '../../../core/coins.dart';

final _supa = Supabase.instance.client;

class DebugHuntPage extends StatefulWidget {
  const DebugHuntPage({super.key});
  @override
  State<DebugHuntPage> createState() => _DebugHuntPageState();
}

class _DebugHuntPageState extends State<DebugHuntPage> {
  bool loading = true;
  String title = '';
  String prompt = '';
  String stacktrace = '';
  String code = '';
  List<Map<String,String>> choices = [];
  String answer = '';
  String? selected;
  bool submitting = false;
  bool? lastResult; // true=ok, false=mal, null=neutro

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(()=>loading = true);
    try {
      final data = await genChallenge({
        'game_type':'debug_hunt','difficulty':'medium','lang_key':'javascript',
      });
      title = (data['title']??'Debug Hunt').toString();
      prompt = (data['prompt']??'').toString();
      stacktrace = (data['stacktrace']??'').toString();
      code = (data['code']??'').toString();
      choices = ((data['choices'] as List?) ?? [])
        .map((e)=>{'id':e['id'].toString(),'text': e['text'].toString()}).toList();
      answer = (data['answer']??'').toString();
      selected = null;
      lastResult = null;
    } finally { if (mounted) setState(()=>loading = false); }
  }

  Future<void> _submit() async {
    if (selected == null) return;
    setState(()=>submitting = true);
    final ok = selected == answer;
    setState(()=>lastResult = ok);
    if (ok) await addCoins(20);
    // guarda y trae nueva ronda tras breve overlay
    final u = _supa.auth.currentUser;
    if (u != null) {
      await _supa.from('sessions').insert({
        'user_id': u.id,
        'game_type':'debug_hunt',
        'lang_key':'javascript',
        'score': ok ? 100 : 0,
        'meta': {'choice': selected}
      });
    }
    await Future.delayed(const Duration(milliseconds: 900));
    setState(()=>submitting = false);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Debug Hunt')),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: loading
                  ? const _OverlayPane(message: 'Preparando reto…', color: Colors.black54)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                        if (prompt.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(prompt, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                        ],
                        const SizedBox(height: 16),
                        _CardBlock(label: 'Stacktrace', text: stacktrace),
                        const SizedBox(height: 8),
                        _CardBlock(label: 'Código', text: code),
                        const SizedBox(height: 16),
                        ...choices.map((c){
                          final isSel = selected == c['id'];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              tileColor: isSel ? Colors.blue.withOpacity(.15) : Colors.white10,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              leading: Radio<String>(
                                value: c['id']!, groupValue: selected,
                                onChanged: (v)=>setState(()=>selected=v),
                              ),
                              title: Text(c['text']!),
                              onTap: ()=>setState(()=>selected=c['id']),
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.center,
                          child: FilledButton.icon(
                            onPressed: submitting || selected==null ? null : _submit,
                            icon: const Icon(Icons.send),
                            label: const Text('Enviar'),
                          ),
                        ),
                      ],
                    ),
              ),
            ),
          ),
          if (submitting) _OverlayPane(
            message: lastResult==null ? 'Enviando…'
                   : lastResult! ? '¡Correcto!' : 'Respuesta incorrecta',
            color: lastResult==null ? Colors.black54
                 : lastResult! ? Colors.green.withOpacity(.60)
                 : Colors.red.withOpacity(.60),
            showTick: lastResult!=null,
            isSuccess: lastResult==true,
          ),
        ],
      ),
    );
  }
}

class _CardBlock extends StatelessWidget {
  const _CardBlock({required this.label, required this.text});
  final String label; final String text;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(fontFamily: 'monospace')),
        ]),
      ),
    );
  }
}

class _OverlayPane extends StatelessWidget {
  const _OverlayPane({required this.message, required this.color, this.showTick=false, this.isSuccess=false});
  final String message; final Color color; final bool showTick; final bool isSuccess;
  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: color,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (showTick) Icon(isSuccess? Icons.check_circle : Icons.cancel, size: 96),
            const SizedBox(height: 12),
            Text(message, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ]),
        ),
      ),
    );
  }
}
