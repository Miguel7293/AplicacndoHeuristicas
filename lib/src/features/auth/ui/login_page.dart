import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/widgets/app_toast.dart';

final _supabase = Supabase.instance.client;

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

/// Heurísticas aplicadas:
/// (1) Feedback: loader en botón + toast en error.
/// (2) Lenguaje claro y cercano.
/// (3) Control/libertad: link a ayuda; navegación a /home tras éxito.
/// (4) Consistencia: botón primario único.
/// (5) Prevención: un solo método de login, sin formularios.
/// (6) Reconocimiento: logo/icono de Google en el botón.
/// (8) Minimalismo: pantalla limpia.
/// (9) Errores claros: muestra AuthException.message.
/// (10) Ayuda accesible.
class _LoginPageState extends State<LoginPage> {
  bool loading = false;
  String? error;

Future<void> _signInWithGoogle() async {
  setState(() {
    loading = true;
    error = null;
  });
  try {
    await Supabase.instance.client.auth.signInWithOAuth(
      OAuthProvider.google, 
    );
  } on AuthException catch (e) {
    setState(() => error = e.message);
    if (mounted) showToast(context, e.message, bg: Colors.red);
  } finally {
    if (mounted) setState(() => loading = false);
  }
}


  @override
  Widget build(BuildContext context) {
    final btnStyle =
        ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(48));

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 8),
              const Text('Bienvenido a Dev Games',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text(
                'Inicia sesión con tu cuenta de Google para continuar.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Único método de autenticación: Google
              ElevatedButton.icon(
                icon: const Icon(Icons.mail_outline),
                style: btnStyle,
                onPressed: loading ? null : _signInWithGoogle,
                label: loading
                    ? const SizedBox(
                        height: 22, width: 22, child: CircularProgressIndicator())
                    : const Text('Entrar con Google'),
              ),

              const SizedBox(height: 12),
              if (error != null)
                Text(error!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center),

              const SizedBox(height: 16),
              TextButton(
                onPressed: () => context.go('/help'),
                child: const Text('¿Necesitas ayuda?'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
