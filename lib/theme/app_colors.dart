import 'package:material_ui/material_ui.dart';

class AppColors {
  // Palette harmonisée avec le dashboard de référence luIngUA_ONLINE_READY.
  static const Color primary = Color(0xFFF2541B);
  static const Color primaryDark = Color(0xFFD93F0B);
  static const Color primaryGlow = Color(0xFFFF7A45);
  static const Color primaryLight = Color(0xFFFFEDE4);

  static const Color background = Color(0xFFFAF7F2);
  // Alias conservé pour les écrans qui utilisent l'ancien nom de la couleur.
  static const Color warmBackground = background;
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFFDF3EA);
  static const Color inputFill = Color(0xFFF3EFE9);

  static const Color textPrimary = Color(0xFF1E1B18);
  static const Color textSecondary = Color(0xFF7A7267);
  static const Color textHint = Color(0xFFBDB5AC);

  static const Color border = Color(0xFFECE5DC);

  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEECEC);
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFFEAFBF0);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningLight = Color(0xFFFFF5DB);

  static const Color lockedBg = Color(0xFFF5F1EC);
  static const Color lockedText = Color(0xFFBDB5AC);

  static const Color secondaryPill = Color(0xFFE0F2F1);
  static const Color secondaryText = Color(0xFF00796B);

  // Couleurs d'accompagnement des compétences et indicateurs.
  static const Color peach = Color(0xFFFFE5D9);
  static const Color purple = Color(0xFF8B5CF6);
  static const Color purpleLight = Color(0xFFF0EBFF);
  static const Color teal = Color(0xFF10A389);
  static const Color tealLight = Color(0xFFE2F7F1);
  static const Color pink = Color(0xFFEC4899);
  static const Color pillBg = Color(0xFFF5F1EC);
  static const Color barBg = Color(0xFFECE5DC);

  static Color? get hintBg => null;
}

/// Palette du mode sombre (utilisée par AppTheme.darkTheme et AppPalette).
class AppColorsDark {
  static const Color background = Color(0xFF14110F);
  static const Color surface = Color(0xFF1F1B18);
  static const Color inputFill = Color(0xFF2A2521);

  static const Color textPrimary = Color(0xFFF5F0EC);
  static const Color textSecondary = Color(0xFFB8AFA8);

  static const Color border = Color(0xFF3A332E);
  static const Color primaryLight = Color(0xFF3A2218);
  static const Color successLight = Color(0xFF173824);
}
