import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:programa_con_heuristicas/src/app.dart';

void main() {
  testWidgets('Carga inicial de la app', (WidgetTester tester) async {
    // Construye la aplicación principal
    await tester.pumpWidget(const AppRoot());

    // Verifica que aparece el texto del login
    expect(find.textContaining('Inicia sesión', findRichText: true), findsOneWidget);
  });
}
