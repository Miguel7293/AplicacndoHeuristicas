import 'package:flutter/material.dart';
import 'router.dart';
import 'core/theme.dart';
import 'core/theme_controller.dart';

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});
  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  @override
  void initState() {
    super.initState();
    themeController.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    themeController.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final seed = themeController.seed;
    return MaterialApp.router(
      title: 'Dev Games — Suite para Programadores',
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light, seed: seed),
      darkTheme: buildAppTheme(Brightness.dark, seed: seed),
      themeMode: ThemeMode.dark, // se ve mejor para “modo monkeytype”
    );
  }
}
