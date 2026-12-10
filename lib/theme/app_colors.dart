import 'package:flutter/material.dart';

class AppColors {
  // Les couleurs de l'identité visuelle de l'application (Branding).
  // Ce sont les couleurs principales que l'on retrouve partout.
  static const Color primary = Color(0xFFF05A22);
  static const Color primaryLight = Color(0xFFFFF0EA);

  // Les couleurs de fond (Backgrounds).
  // Utilisées pour les écrans principaux et les surfaces (cartes, inputs).
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Colors.white;
  static const Color inputFill = Color(0xFFF5F5F5);

  // Les couleurs réservées aux textes (Typography).
  // textPrimary pour les titres, textSecondary pour les descriptions.
  static const Color textPrimary = Color(0xFF1E1E1E);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textHint = Color(0xFFBDBDBD);

  // Les couleurs pour les bordures et les séparateurs (Borders & Dividers).
  static const Color border = Color(0xFFE0E0E0);

  // Les couleurs "Sémantiques" (Semantic Colors).
  // Elles ont une signification universelle : Vert = Succès, Rouge = Erreur.
  static const Color error = Color(0xFFF44336);
  static const Color success = Color(0xFF00C853);
  static const Color successLight = Color(0xFFE8F5E9);

  // Les couleurs liées à l'état des composants (Component States).
  // Exemple : une carte d'unité verrouillée sera grise.
  static const Color lockedBg = Color(0xFFF5F5F5);
  static const Color lockedText = Color(0xFFBDBDBD);

  // Les couleurs d'accentuation (Accents).
  // Couleurs secondaires utilisées pour faire ressortir des petits éléments (tags, badges).
  static const Color secondaryPill = Color(0xFFE0F2F1);
  static const Color secondaryText = Color(0xFF00796B);

  // Écrans « Crée ton profil » et « Accueil » (design)
  static const Color warmBackground = Color(0xFFFDF9F6);
  static const Color pillBg = Color(0xFFF3F3F3);
  static const Color barBg = Color(0xFFF1EFF5);
  static const Color hintBg = Color(0xFFFDF4D7);
  static const Color hintAccent = Color(0xFFF5B83D);
  static const Color peach = Color(0xFFFFD9CC);
  static const Color purple = Color(0xFF8E3FD9);
  static const Color purpleLight = Color(0xFFEBDDFA);
  static const Color teal = Color(0xFF3CCDB5);
  static const Color tealLight = Color(0xFFD3F7F1);
}
