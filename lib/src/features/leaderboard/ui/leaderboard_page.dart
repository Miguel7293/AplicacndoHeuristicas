import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _supabase = Supabase.instance.client;

/// Leaderboard simple (lectura pública sugerida en RLS).
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    try {
      final data = await _supabase
          .from('leaderboard')
          .select()
          .order('best_score', ascending: false)
          .limit(50);
      rows = List<Map<String, dynamic>>.from(data);
    } catch (_) {
      rows = [];
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final r = rows[i];
                return ListTile(
                  leading: Text('#${i + 1}'),
                  title: Text(r['lang_key'] ?? 'typing'),
                  subtitle: Text('WPM: ${r['best_wpm'] ?? '-'}   Acc: ${r['best_accuracy'] ?? '-'}%'),
                  trailing: Text('${r['best_score'] ?? 0} pts'),
                );
              },
            ),
    );
  }
}
