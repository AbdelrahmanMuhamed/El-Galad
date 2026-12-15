import 'package:flutter/material.dart';

/// هوية «حلبة قهوة بلدي»: أسود فحمي، أحمر غامق، دهبي، ونصوص بلون قطع الدومينو.
abstract final class AppColors {
  static const background = Color(0xFF141110);
  static const surface = Color(0xFF1E1917);
  static const surfaceHigh = Color(0xFF2A2320);
  static const primary = Color(0xFFB3202A);
  static const accent = Color(0xFFE0A83A);
  static const ivory = Color(0xFFF4EDE0);
  static const ivoryDim = Color(0xFFB9B0A2);
  static const danger = Color(0xFFD64545);
}

abstract final class AppFonts {
  static const display = 'Lalezar';
  static const body = 'Cairo';
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.primary,
    onPrimary: AppColors.ivory,
    secondary: AppColors.accent,
    onSecondary: AppColors.background,
    surface: AppColors.surface,
    onSurface: AppColors.ivory,
    error: AppColors.danger,
    onError: AppColors.ivory,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: AppFonts.body,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      foregroundColor: AppColors.ivory,
      titleTextStyle: TextStyle(
        fontFamily: AppFonts.display,
        fontSize: 24,
        color: AppColors.ivory,
      ),
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontFamily: AppFonts.display, color: AppColors.ivory),
      displayMedium: TextStyle(fontFamily: AppFonts.display, color: AppColors.ivory),
      headlineMedium: TextStyle(fontFamily: AppFonts.display, color: AppColors.ivory),
      titleLarge: TextStyle(fontFamily: AppFonts.display, fontSize: 22, color: AppColors.ivory),
      bodyLarge: TextStyle(fontFamily: AppFonts.body, fontSize: 16, color: AppColors.ivory),
      bodyMedium: TextStyle(fontFamily: AppFonts.body, fontSize: 14, color: AppColors.ivory),
      labelLarge: TextStyle(fontFamily: AppFonts.body, fontSize: 16, color: AppColors.ivory),
    ),
    dividerTheme: const DividerThemeData(color: Color(0x332A2320), space: 1),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(fontFamily: AppFonts.body, color: AppColors.ivory),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
