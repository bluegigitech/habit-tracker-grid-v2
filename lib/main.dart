import 'package:flutter/material.dart';
import 'models/habit.dart';
import 'screens/home_screen.dart';
import 'services/habit_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = HabitStore()..load();
  runApp(HabitGridApp(store: store));
}

class HabitGridApp extends StatefulWidget {
  final HabitStore store;

  const HabitGridApp({super.key, required this.store});

  @override
  State<HabitGridApp> createState() => _HabitGridAppState();
}

class _HabitGridAppState extends State<HabitGridApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.store.syncFromNativeIfDirty();
    }
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF22C55E),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF6F7F9),
    );
  }

  ThemeData _buildDarkTheme({required bool pureBlack}) {
    final base = ColorScheme.fromSeed(
      seedColor: const Color(0xFF22C55E),
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: pureBlack
          ? base.copyWith(
              surface: const Color(0xFF000000),
              surfaceContainerLow: const Color(0xFF111114),
              surfaceContainerHigh: const Color(0xFF1B1B20),
            )
          : base,
      scaffoldBackgroundColor: pureBlack ? const Color(0xFF000000) : null,
      appBarTheme: pureBlack
          ? const AppBarTheme(backgroundColor: Color(0xFF000000))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final choice = widget.store.settings.themeChoice;
        ThemeMode mode;
        bool amoled = false;

        switch (choice) {
          case AppThemeChoice.system:
            mode = ThemeMode.system;
            break;
          case AppThemeChoice.light:
            mode = ThemeMode.light;
            break;
          case AppThemeChoice.dark:
            mode = ThemeMode.dark;
            break;
          case AppThemeChoice.amoled:
            mode = ThemeMode.dark;
            amoled = true;
            break;
        }

        return MaterialApp(
          title: 'HabitGrid',
          debugShowCheckedModeBanner: false,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(pureBlack: amoled),
          themeMode: mode,
          home: HomeScreen(store: widget.store),
        );
      },
    );
  }
}
