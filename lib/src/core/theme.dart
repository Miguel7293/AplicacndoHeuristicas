import 'package:flutter/material.dart';
import 'design_system.dart';

ThemeData buildAppTheme(Brightness brightness, {Color seed = AppColors.seed}) {
  final cs = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);

  return ThemeData(
    colorScheme: cs,
    useMaterial3: true,
    scaffoldBackgroundColor:
        brightness == Brightness.dark ? AppColors.surfaceDim : null,
    cardTheme: CardTheme(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.lg)),
      margin: EdgeInsets.zero,
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.sm)),
      backgroundColor: AppColors.chipBg,
      labelStyle: const TextStyle(color: AppColors.chipFg, fontSize: 14),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      showCloseIcon: true,
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 16),
      titleLarge: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
      headlineSmall: mono,
    ),
  );
}
