import 'package:flutter/material.dart';

/// Tutorial breve y visible — Heurística (10).
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final bullet = (String s) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [const Text('• '), Expanded(child: Text(s))],
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Tutorial y Ayuda')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Cómo jugar "Code Type Racer"', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          bullet('Escribe la palabra/fragmento EXACTO y presiona Espacio o Enter para validar.'),
          bullet('Acierto = +10 puntos y aumenta tu racha. Error = pierdes 1 vida.'),
          bullet('Esc = Pausa. Reanudar para seguir.'),
          bullet('Puedes activar “Ignorar tildes” en la parte inferior (móviles).'),
          const Divider(height: 32),

          Text('10 Heurísticas de Nielsen (cómo las aplicamos)', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          bullet('Visibilidad: HUD con Vidas, Puntos, Tiempo, WPM y Precisión.'),
          bullet('Correspondencia: lenguaje claro y cercano al usuario.'),
          bullet('Control y libertad: Pausa, Reintentar y Salir con confirmación.'),
          bullet('Consistencia y estándares: colores y posiciones uniformes.'),
          bullet('Prevención de errores: validaciones, confirmaciones y separación de acciones.'),
          bullet('Reconocimiento vs recuerdo: reglas visibles y tooltips.'),
          bullet('Flexibilidad/eficiencia: atajos (Esc, Enter) y opciones de dificultad.'),
          bullet('Diseño minimalista: UI limpia enfocada en el objetivo.'),
          bullet('Errores con diagnóstico y solución propuesta.'),
          bullet('Ayuda accesible desde AppBar y tutorial inicial.'),
        ],
      ),
    );
  }
}
