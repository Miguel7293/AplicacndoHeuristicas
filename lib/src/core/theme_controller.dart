import 'package:flutter/material.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._seed);
  Color _seed;
  Color get seed => _seed;

  void updateSeed(Color c) {
    _seed = c;
    notifyListeners();
  }
}

// Acceso global simple
final themeController = ThemeController(const Color(0xFF7C7BFF));
