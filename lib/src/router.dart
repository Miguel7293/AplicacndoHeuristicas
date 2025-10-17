import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'features/auth/ui/login_page.dart';
import 'features/home/ui/home_page.dart';
import 'features/help/ui/help_page.dart';
import 'features/leaderboard/ui/leaderboard_page.dart';
import 'features/game_typing/ui/typing_page.dart';
import 'features/profile/ui/profile_page.dart';
import 'features/syntax_fixer/ui/syntax_fixer_page.dart';
import 'features/token_builder/ui/token_builder_page.dart';
import 'features/debug_hunt/ui/debug_hunt_page.dart';
import 'features/output_predictor/ui/output_predictor_page.dart';
import 'features/shop/ui/shop_page.dart';


final _supabase = Supabase.instance.client;


final appRouter = GoRouter(
  initialLocation: '/login',
  routes: [
    GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
    GoRoute(path: '/home', builder: (_, __) => const HomePage()),
    GoRoute(path: '/help', builder: (_, __) => const HelpPage()),
    GoRoute(path: '/leaderboard', builder: (_, __) => const LeaderboardPage()),
    GoRoute(path: '/game/typing', builder: (_, __) => const TypingPage()),
    GoRoute(path: '/profile', builder: (_, __) => const ProfilePage()),
    GoRoute(path: '/syntax-fixer', builder: (_, __) => const SyntaxFixerPage()),
    GoRoute(path: '/token-builder', builder: (_, __) => const TokenBuilderPage()),
    GoRoute(path: '/debug-hunt', builder: (_, __) => const DebugHuntPage()),
    GoRoute(path: '/output-predictor', builder: (_, __) => const OutputPredictorPage()),
    GoRoute(path: '/shop', builder: (_, __) => const ShopPage()),

  ],
  errorBuilder: (context, state) => Scaffold(
    appBar: AppBar(title: const Text('Error de rutas')),
    body: Center(child: Text(state.error.toString())),
  ),
  redirect: (ctx, st) {
    final logged = _supabase.auth.currentSession != null;
    final atLogin = st.matchedLocation == '/login';
    if (!logged && !atLogin) return '/login';
    if (logged && atLogin) return '/home';
    return null;
  },
);
