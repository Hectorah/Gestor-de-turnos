import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Configuración de temas globales para la aplicación usando Material 3.
class AppTheme {
  AppTheme._();

  /// Tema para interfaces claras (Kiosco y Panel de Control)
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.kioskSurface,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: AppColors.kioskBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.kioskSurface,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.kioskTextPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.kioskTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.kioskSurface,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.kioskCardBorder),
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.kioskTextPrimary,
          fontWeight: FontWeight.bold,
        ),
        bodyMedium: TextStyle(
          color: AppColors.kioskTextSecondary,
        ),
      ),
    );
  }

  /// Tema de alto contraste para interfaces oscuras (Visor LED)
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
        primary: AppColors.primary,
        secondary: AppColors.ledNeonCyan,
        surface: AppColors.ledCardBackground,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: AppColors.ledBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.ledBackground,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.ledTextPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.ledTextPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          color: AppColors.ledTextPrimary,
          fontWeight: FontWeight.bold,
        ),
        bodyMedium: TextStyle(
          color: AppColors.ledTextSecondary,
        ),
      ),
    );
  }
}
