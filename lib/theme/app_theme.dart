import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_dimensions.dart'; // Ajouté pour utiliser les dimensions centralisées
import 'app_text_styles.dart';

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      // Active Material Design 3 (le standard actuel de Flutter)
      useMaterial3: true,
      
      // Définit la couleur de fond par défaut de tous les écrans
      scaffoldBackgroundColor: AppColors.background,
      
      // Définit la palette de couleurs globale de l'application
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
        error: AppColors.error,
      ),
      
      // Associe les styles de texte globaux (Material 3 à nos styles personnalisés)
      textTheme: const TextTheme(
        displayLarge: AppTextStyles.h1,
        displayMedium: AppTextStyles.h2,
        bodyLarge: AppTextStyles.body,
        bodyMedium: AppTextStyles.bodySecondary,
      ),
      
      // Style par défaut de la barre d'application (App Bar)
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),

      // Style par défaut des boutons (Evite de re-styliser chaque bouton)
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            // Utilise la dimension centralisée au lieu du nombre "30" écrit en dur
            borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
          ),
        ),
      ),

      // Style par défaut des champs de texte (Pour que les champs soient homogènes)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
    );
  }
}