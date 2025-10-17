import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';

final _supa = Supabase.instance.client;

/// Invoca la Edge Function `gen-challenge` usando el cliente oficial.
/// No necesitas supabaseUrl ni supabaseKey.
Future<Map<String, dynamic>> genChallenge(Map<String, dynamic> payload) async {
  final res = await _supa.functions.invoke(
    'gen-challenge',
    body: payload,
  );

  if (res.status != 200) {
    // res.data puede venir como String o Map, lo normalizamos para log
    final err = res.data is String ? res.data : jsonEncode(res.data);
    throw Exception('gen-challenge ${res.status}: $err');
  }

  // La SDK puede devolver String o Map; normalizamos a Map<String, dynamic>
  final data = res.data is String
      ? jsonDecode(res.data as String)
      : res.data;

  return Map<String, dynamic>.from(data as Map);
}
