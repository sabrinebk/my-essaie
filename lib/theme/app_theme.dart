import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/settings_controller.dart';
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

  // ── MODE SOMBRE ──
  // Le mode sombre est produit par un filtre appliqué sur toute l'application
  // (voir DarkModeLayer plus bas) : les anciens écrans utilisent des couleurs
  // fixes (AppColors.* en `const`) qui ne peuvent pas suivre un thème.
  // Le thème « sombre » reste donc basé sur le thème clair : c'est le filtre
  // qui inverse la luminosité. Ainsi AppPalette.of(context) renvoie toujours
  // la palette claire et rien n'est inversé deux fois.
  static ThemeData get darkTheme => lightTheme;

  /// À donner à MaterialApp.builder : applique le filtre en mode sombre.
  static Widget appBuilder(BuildContext context, Widget? child) {
    return DarkModeLayer(child: child ?? const SizedBox.shrink());
  }
}

// ── FILTRE DU MODE SOMBRE ──

/// Inverse la luminosité en gardant les teintes : blanc -> gris très foncé,
/// texte foncé -> clair, orange -> orange un peu plus clair.
const ColorFilter kDarkModeFilter = ColorFilter.matrix(<double>[
  0.5748, -1.4304, -0.1444, 0, 270.3,
  -0.4252, -0.4304, -0.1444, 0, 270.3,
  -0.4252, -1.4304, 0.8556, 0, 270.3,
  0, 0, 0, 1, 0,
]);

bool get isDarkMode => SettingsController.instance.themeMode == ThemeMode.dark;

/// Enveloppe de toute l'application (MaterialApp.builder).
class DarkModeLayer extends StatelessWidget {
  final Widget child;
  const DarkModeLayer({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, authSnapshot) {
        final isInsideApp = authSnapshot.data != null;
        return ListenableBuilder(
          listenable: SettingsController.instance,
          builder: (context, _) => isInsideApp && isDarkMode
              ? ColorFiltered(colorFilter: kDarkModeFilter, child: child)
              : child,
        );
      },
    );
  }
}

/// À placer autour d'une image (avatar, illustration) : applique le même
/// filtre une seconde fois, ce qui rend à l'image ses couleurs d'origine.
class KeepColors extends StatelessWidget {
  final Widget child;
  const KeepColors({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SettingsController.instance,
      builder: (context, _) => isDarkMode
          ? ColorFiltered(colorFilter: kDarkModeFilter, child: child)
          : child,
    );
  }
}
