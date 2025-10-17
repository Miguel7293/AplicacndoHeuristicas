import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/design_system.dart';

final _supa = Supabase.instance.client;

/// Calcula racha de días a partir de sessions.finished_at (fechas truncadas a día).
int calcStreak(List<DateTime> days) {
  if (days.isEmpty) return 0;
  days.sort((a, b) => b.compareTo(a)); // desc
  int streak = 1;
  DateTime prev = DateTime(days.first.year, days.first.month, days.first.day);
  for (int i = 1; i < days.length; i++) {
    final d = DateTime(days[i].year, days[i].month, days[i].day);
    final diff = prev.difference(d).inDays;
    if (diff == 0) continue;        // mismo día, ignora duplicados
    if (diff == 1) {
      streak++;
      prev = d;
    } else {
      break;
    }
  }
  return streak;
}

/* ───────────────────────────── HOME ───────────────────────────── */

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool loading = true;
  int streak = 0;
  int bestScoreTyping = 0;
  double bestWpmTyping = 0;
  String displayName = '';
  String? avatar;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    final uid = _supa.auth.currentUser?.id;
    if (uid == null) {
      if (mounted) setState(() => loading = false);
      return;
    }

    try {
      // Perfil
      final profile = await _supa
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();

      displayName = (profile?['full_name'] as String?)?.trim().isNotEmpty == true
          ? profile!['full_name'] as String
          : (_supa.auth.currentUser?.email ?? '');
      avatar = profile?['avatar_url'] as String?;

      // Racha
      final sessions = await _supa
          .from('sessions')
          .select('finished_at')
          .eq('user_id', uid)
          .order('finished_at', ascending: false)
          .limit(200);

      final dates = (sessions as List)
          .where((e) => e['finished_at'] != null)
          .map<DateTime>((e) => DateTime.parse(e['finished_at'] as String))
          .toList();

      streak = calcStreak(dates);

      // Mejor typing (texto)
      final lb = await _supa
          .from('leaderboard')
          .select()
          .eq('user_id', uid)
          .eq('game_type', 'type_racer')
          .eq('lang_key', 'typing')
          .maybeSingle();

      bestScoreTyping = (lb?['best_score'] ?? 0) as int;
      bestWpmTyping = ((lb?['best_wpm'] ?? 0) as num?)?.toDouble() ?? 0.0;
    } catch (_) {
      // evita romper la UI si hay error silencioso
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _supa.auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dev Games'),
        actions: [
          IconButton(
            tooltip: 'Leaderboard',
            onPressed: () => context.go('/leaderboard'),
            icon: const Icon(Icons.leaderboard),
          ),
          IconButton(
            tooltip: 'Ayuda',
            onPressed: () => context.go('/help'),
            icon: const Icon(Icons.help_outline),
          ),
          IconButton(
            tooltip: 'Perfil',
            onPressed: () => context.go('/profile'),
            icon: CircleAvatar(
              radius: 12,
              backgroundImage:
                  (avatar != null && avatar!.isNotEmpty) ? NetworkImage(avatar!) : null,
              child: (avatar == null || avatar!.isEmpty)
                  ? Text((user?.email?.substring(0, 1) ?? '?').toUpperCase())
                  : null,
            ),
          ),
          IconButton(
            tooltip: 'Salir',
            onPressed: () async {
              await _supa.auth.signOut();
              if (context.mounted) context.go('/login');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                _Header(
                  name: displayName,
                  email: user?.email ?? '',
                  avatarUrl: avatar,
                  streak: streak,
                  bestScoreTyping: bestScoreTyping,
                  bestWpmTyping: bestWpmTyping,
                ),
                const SizedBox(height: Gap.xl),
                Text('Juegos disponibles', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: Gap.md),
                _buildGamesGrid(context),
              ],
            ),
    );
  }

  /// Grid responsivo con tarjetas elevables al hover.
  Widget _buildGamesGrid(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      int cross = 1;
      if (w >= 1200) cross = 4;
      else if (w >= 900) cross = 3;
      else if (w >= 600) cross = 2;

      return GridView.count(
        crossAxisCount: cross,
        crossAxisSpacing: Gap.md,
        mainAxisSpacing: Gap.md,
        childAspectRatio: 4 / 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          HoverGameCard(
            title: 'Code Type Racer',
            subtitle: 'Velocidad y precisión (texto / código).',
            icon: Icons.keyboard_alt_outlined,
            onTap: () => context.push('/game/typing'),
          ),
          HoverGameCard(
            title: 'Syntax Fixer',
            subtitle: 'Corrige el snippet y pasa los tests.',
            icon: Icons.build_outlined,
            onTap: () => context.push('/syntax-fixer'),
          ),
          HoverGameCard(
            title: 'Token Builder',
            subtitle: 'Arrastra tokens y arma la sentencia.',
            icon: Icons.extension_outlined,
            onTap: () => context.push('/token-builder'),
          ),
          HoverGameCard(
            title: 'Debug Hunt',
            subtitle: 'Encuentra el bug en el código/stacktrace.',
            icon: Icons.bug_report_outlined,
            onTap: () => context.push('/debug-hunt'),
          ),
          HoverGameCard(
            title: 'Output Predictor',
            subtitle: '¿Qué imprime? Trampas de lenguaje.',
            icon: Icons.auto_awesome_outlined,
            onTap: () => context.push('/output-predictor'),
          ),
          HoverGameCard(
            title: 'Tienda',
            subtitle: 'Skins, temas y boosts.',
            icon: Icons.storefront_outlined,
            onTap: () => context.push('/shop'),
          ),
        ],
      );
    });
  }
}

/* ─────────────────────────── Widgets ─────────────────────────── */

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.streak,
    required this.bestScoreTyping,
    required this.bestWpmTyping,
  });

  final String name;
  final String email;
  final String? avatarUrl;
  final int streak;
  final int bestScoreTyping;
  final double bestWpmTyping;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: Row(
          children: [
            CircleAvatar(
              radius: 36,
              backgroundImage:
                  (avatarUrl != null && avatarUrl!.isNotEmpty) ? NetworkImage(avatarUrl!) : null,
              child: (avatarUrl == null || avatarUrl!.isEmpty)
                  ? Text(email.isNotEmpty ? email.substring(0, 1).toUpperCase() : '?')
                  : null,
            ),
            const SizedBox(width: Gap.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(email, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: Gap.md),
                  Wrap(spacing: Gap.sm, runSpacing: Gap.sm, children: [
                    const _Badge(icon: Icons.local_fire_department, label: 'Racha'),
                    Text('${streak}d'),
                    const SizedBox(width: Gap.md),
                    const _Badge(icon: Icons.military_tech, label: 'Mejor puntaje'),
                    Text('$bestScoreTyping'),
                    const SizedBox(width: Gap.md),
                    const _Badge(icon: Icons.speed, label: 'Mejor WPM'),
                    Text(bestWpmTyping.toStringAsFixed(1)),
                  ]),
                ],
              ),
            ),
            FilledButton.icon(
              onPressed: () => context.push('/profile'),
              icon: const Icon(Icons.edit),
              label: const Text('Editar perfil'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 18, color: Colors.white),
      label: Text(label),
    );
  }
}

/// Tarjeta elevable con hover (única versión para evitar choques de nombre).
class HoverGameCard extends StatefulWidget {
  const HoverGameCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<HoverGameCard> createState() => _HoverGameCardState();
}

class _HoverGameCardState extends State<HoverGameCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit:  (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        transform: _hover ? Matrix4.translationValues(0, -6, 0) : Matrix4.identity(),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withOpacity(.6),
          borderRadius: BorderRadius.circular(R.lg),
          border: Border.all(color: Colors.white10),
          boxShadow: _hover
              ? [BoxShadow(color: Colors.black.withOpacity(.25), blurRadius: 18, offset: const Offset(0, 8))]
              : const [],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.lg),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: Colors.white12,
                  child: Icon(widget.icon),
                ),
                const SizedBox(height: Gap.md),
                Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: Gap.xs),
                Text(widget.subtitle, style: const TextStyle(color: Colors.white70)),
                const Spacer(),
                Row(
                  children: const [
                    Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white70),
                    SizedBox(width: 6),
                    Text('Jugar', style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
