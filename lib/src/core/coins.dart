import 'package:supabase_flutter/supabase_flutter.dart';
final _supa = Supabase.instance.client;

Future<void> addCoins(int amount) async {
  final uid = _supa.auth.currentUser?.id;
  if (uid == null) return;
  await _supa.rpc('increment_user_coins', params: {'p_uid': uid, 'p_amount': amount});
}
