import 'package:flutter/material.dart';

class AppColors {
  static const Color bg = Color(0xFF0B0B0D);
  static const Color surface = Color(0xFF151518);
  static const Color surfaceHigh = Color(0xFF1F1F24);
  static const Color neon = Color(0xFF39FF14);
  static const Color neonDim = Color(0x3339FF14);
  static const Color textMuted = Color(0xFF9A9AA3);
  static const Color warning = Color(0xFFFFB020);
}

class AppTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.dark(
      primary: AppColors.neon,
      onPrimary: Colors.black,
      secondary: AppColors.neon,
      surface: AppColors.surface,
      onSurface: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bg,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.neon,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.neonDim,
      ),
    );
  }
}
