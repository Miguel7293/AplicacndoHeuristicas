import 'package:supabase_flutter/supabase_flutter.dart';
final _supa = Supabase.instance.client;

class ProfileRepo {
  Future<Map<String, dynamic>?> getProfile() async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return null;
    return await _supa.from('profiles').select().eq('id', uid).maybeSingle();
  }

  Future<void> updateProfile({
    String? fullName,
    String? avatarUrl,
    int? themeSeed,
  }) async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) return;
    await _supa.from('profiles').update({
      if (fullName != null) 'full_name': fullName,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (themeSeed != null) 'theme_seed': themeSeed,
    }).eq('id', uid);
  }
}
