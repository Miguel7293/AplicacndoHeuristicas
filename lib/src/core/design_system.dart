import 'package:flutter/material.dart';

/// 🎨 Colores centralizados (puedes cambiarlos en un solo lugar)
class AppColors {
  static const seed = Color(0xFF7C7BFF);           // morado base
  static const surfaceDim = Color(0xFF15151A);     // fondos oscuros
  static const surface = Color(0xFF1B1C22);
  static const surfaceHigh = Color(0xFF22232B);

  static const success = Color(0xFF3CCB7F);
  static const warning = Color(0xFFFFC857);
  static const error = Color(0xFFFF6B6B);

  // Chips / badges
  static const chipBg = Color(0xFF2B2C34);
  static const chipFg = Color(0xFFEAEAF0);
}

/// 📐 Espaciados y radios
class Gap {
  static const xxs = 4.0;
  static const xs  = 8.0;
  static const sm  = 12.0;
  static const md  = 16.0;
  static const lg  = 24.0;
  static const xl  = 32.0;
  static const xxl = 48.0;
}

class R {
  static const sm = 10.0;
  static const md = 16.0;
  static const lg = 20.0;
}

/// 🔤 Tipos de texto monospace para código
const mono = TextStyle(fontFamily: 'monospace');
