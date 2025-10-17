import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_system.dart';
import '../../../core/theme_controller.dart';
import '../data/profile_repo.dart';

final _supa = Supabase.instance.client;

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final repo = ProfileRepo();
  final nameCtrl = TextEditingController();
  final avatarCtrl = TextEditingController();
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    setState(() { loading = true; error = null; });
    try {
      final uid = _supa.auth.currentUser!.id;
      var p = await repo.getProfile();

      // Fallback: si no existe, créalo para evitar pantallas colgadas
      if (p == null) {
        await _supa.from('profiles').insert({
          'id': uid,
          'email': _supa.auth.currentUser?.email,
          'full_name': _supa.auth.currentUser?.email,
        });
        p = await repo.getProfile();
      }

      nameCtrl.text = (p?['full_name'] ?? _supa.auth.currentUser?.email ?? '').toString();
      avatarCtrl.text = (p?['avatar_url'] ?? '').toString();
      final seed = p?['theme_seed'] as int?;
      if (seed != null) themeController.updateSeed(Color(seed));
    } on AuthException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No pudimos cargar tu perfil.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _save() async {
    setState(() { loading = true; error = null; });
    try {
      final name = nameCtrl.text.trim();
      if (name.isEmpty) throw Exception('El nombre no puede estar vacío.');
      final avatar = avatarCtrl.text.trim();
      if (avatar.isNotEmpty && !avatar.startsWith('http')) {
        throw Exception('La URL del avatar debe iniciar con http(s).');
      }
      await repo.updateProfile(
        fullName: name,
        avatarUrl: avatar.isEmpty ? null : avatar,
        themeSeed: themeController.seed.value,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perfil actualizado ✅')),
      );
      context.pop(); // volver
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    avatarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _supa.auth.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Tu perfil')),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Row(
            children: [
              OutlinedButton(onPressed: loading ? null : _bootstrap, child: const Text('Cancelar')),
              const SizedBox(width: Gap.sm),
              FilledButton.icon(
                onPressed: loading ? null : _save,
                icon: const Icon(Icons.save),
                label: const Text('Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
      body: loading
          ? const _ProfileSkeleton()
          : ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.lg),
                    child: Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 42,
                              backgroundImage: (avatarCtrl.text.isNotEmpty)
                                  ? NetworkImage(avatarCtrl.text)
                                  : null,
                              child: (avatarCtrl.text.isEmpty)
                                  ? Text((user?.email?.substring(0, 1) ?? '?').toUpperCase())
                                  : null,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(6.0),
                                  child: Icon(Icons.edit, size: 16, color: Colors.white),
                                ),
                              ),
                            )
                          ],
                        ),
                        const SizedBox(width: Gap.lg),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(user?.email ?? '', style: const TextStyle(color: Colors.white70)),
                              const SizedBox(height: Gap.xs),
                              TextField(
                                controller: nameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Nombre para mostrar',
                                  helperText: 'Será visible en leaderboard y comunidad.',
                                ),
                              ),
                              const SizedBox(height: Gap.sm),
                              TextField(
                                controller: avatarCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'URL de avatar (opcional)',
                                  helperText: 'Pega una imagen https o déjalo vacío.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Gap.lg),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Gap.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Apariencia', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: Gap.sm),
                        Wrap(
                          spacing: Gap.sm,
                          children: [
                            for (final c in [
                              const Color(0xFF7C7BFF),
                              const Color(0xFFFF6B6B),
                              const Color(0xFF3CCB7F),
                              const Color(0xFFFFC857),
                              const Color(0xFF00B8D9),
                            ])
                              ChoiceChip(
                                label: Container(width: 20, height: 20),
                                selected: themeController.seed.value == c.value,
                                onSelected: (_) => setState(() => themeController.updateSeed(c)),
                                selectedColor: c,
                                backgroundColor: c.withOpacity(.25),
                                labelPadding: const EdgeInsets.all(12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: Gap.lg),
                  Text(error!, style: const TextStyle(color: Colors.red)),
                ]
              ],
            ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();
  @override
  Widget build(BuildContext context) {
    Widget box([double h = 16, double w = 120]) => Container(
          height: h,
          width: w,
          decoration: BoxDecoration(
            color: Colors.white12,
            borderRadius: BorderRadius.circular(8),
          ),
        );

    return Padding(
      padding: const EdgeInsets.all(Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const CircleAvatar(radius: 42, backgroundColor: Colors.white12),
            const SizedBox(width: Gap.lg),
            box(20, 220),
          ]),
          const SizedBox(height: Gap.lg),
          box(20, 300),
          const SizedBox(height: Gap.sm),
          box(20, 240),
        ],
      ),
    );
  }
}
