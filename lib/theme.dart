import 'package:material_ui/material_ui.dart';

/// Couleurs reprises du thème sombre du site (variables.css).
class VeldraColors {
  VeldraColors._();
  static const primary = Color(0xFF4F7CFF);
  static const accent = Color(0xFF00D2B8);
  static const background = Color(0xFF0E1117);
  static const surface = Color(0xFF161B22);
  static const surfaceRaised = Color(0xFF1E242D);
  static const border = Color(0xFF2A313C);
  static const text = Color(0xFFEEF3F9);
  static const textMuted = Color(0xFFAEB9C4);
  static const success = Color(0xFF2ECC71);
  static const danger = Color(0xFFF04452);
  static const gold = Color(0xFFFFC34D);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: VeldraColors.primary,
    brightness: Brightness.dark,
  ).copyWith(
    primary: VeldraColors.primary,
    secondary: VeldraColors.accent,
    surface: VeldraColors.surface,
    error: VeldraColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: VeldraColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: VeldraColors.background,
      foregroundColor: VeldraColors.text,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: const CardThemeData(
      color: VeldraColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        side: BorderSide(color: VeldraColors.border),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: VeldraColors.surfaceRaised,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: VeldraColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: VeldraColors.border),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: VeldraColors.surface,
      indicatorColor: Color(0x334F7CFF),
    ),
  );
}
