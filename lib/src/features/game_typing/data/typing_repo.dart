import 'package:supabase_flutter/supabase_flutter.dart';

final _supabase = Supabase.instance.client;

/// Inserta una sesión y sus métricas mínimas.
/// RLS: el user sólo debe poder insertar/leer sus filas.
class TypingRepo {
  Future<void> saveSession({
    required String langKey,
    required int score,
    required double wpm,
    required double accuracy,
    required int maxStreak,
    required int livesLeft,
    required int durationSec,
  }) async {
    final uid = _supabase.auth.currentUser?.id;
    await _supabase.from('sessions').insert({
      'user_id': uid,
      'game_type': 'type_racer',
      'lang_key': langKey,
      'difficulty': 'easy',
      'duration_sec': durationSec,
      'finished_at': DateTime.now().toIso8601String(),
      'score': score,
      'wpm': wpm,
      'accuracy': accuracy,
      'max_streak': maxStreak,
      'lives_left': livesLeft,
    });

    // Opcional: actualizar leaderboard por RPC o lógica simple:
    await _supabase.rpc('upsert_leaderboard', params: {
      'p_user_id': uid,
      'p_game_type': 'type_racer',
      'p_lang_key': langKey,
      'p_score': score,
      'p_wpm': wpm,
      'p_accuracy': accuracy,
    });
  }
}
