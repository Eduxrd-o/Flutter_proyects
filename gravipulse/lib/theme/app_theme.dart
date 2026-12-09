import 'package:material_ui/material_ui.dart';

/// Paleta Western-Bizarre inspirada en JoJo's: Steel Ball Run.
class AppColors {
  static const Color background = Color(0xFF0E091A);
  static const Color surface = Color(0xFF1A122E);
  static const Color surfaceLight = Color(0xFF281C45);

  /// Verde metalico de la Steel Ball de Gyro Zeppeli.
  static const Color steelGreen = Color(0xFF22E584);
  static const Color steelDark = Color(0xFF0B6B3B);

  /// Alias principal de acento energetico (usado en bordes y HUD).
  static const Color cyan = Color(0xFF22E584);

  /// Magenta bizarre (barreras, Stands enemigos, D4C).
  static const Color magenta = Color(0xFFFF2E93);

  /// Oro del Golden Spin y Reliquias del Cadaver Santo.
  static const Color gold = Color(0xFFFFD166);

  /// Verde meta / energia.
  static const Color emerald = Color(0xFF22E584);

  /// Violeta dimensional D4C / Tusk.
  static const Color purple = Color(0xFFA855F7);

  /// Arena del desierto de Arizona.
  static const Color sand = Color(0xFFD99B52);

  /// Hielo de las Montanas Rocosas.
  static const Color frost = Color(0xFF38BDF8);

  static const Color danger = Color(0xFFFF4D6D);
  static const Color textPrimary = Color(0xFFF8F5FF);
  static const Color textSecondary = Color(0xFFB3A7C9);
}

class AppTheme {
  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.gold,
        secondary: AppColors.steelGreen,
        tertiary: AppColors.magenta,
        surface: AppColors.surface,
        error: AppColors.danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: AppColors.gold,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: AppColors.gold.withValues(alpha: 0.28),
            width: 1.2,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.background,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 15,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}
