import 'package:material_ui/material_ui.dart';

class AppColors {
  // ── TA PALETTE D'ORIGINE ──
  static const Color primary = Color(0xFFF05A22);
  static const Color primaryLight = Color(0xFFFFF0EA);

  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Colors.white;
  static const Color inputFill = Color(0xFFF5F5F5);

  static const Color textPrimary = Color(0xFF1E1E1E);
  static const Color textSecondary = Color(0xFF757575);
  static const Color textHint = Color(0xFFBDBDBD);

  static const Color border = Color(0xFFE0E0E0);

  static const Color error = Color(0xFFF44336);
  static const Color success = Color(0xFF00C853);
  static const Color successLight = Color(0xFFE8F5E9);

  static const Color lockedBg = Color(0xFFF5F5F5);
  static const Color lockedText = Color(0xFFBDBDBD);

  static const Color secondaryPill = Color(0xFFE0F2F1);
  static const Color secondaryText = Color(0xFF00796B);

  // ── COULEURS AJOUTÉES POUR LE DASHBOARD (Meriem) ──
  static const Color warmBackground = Color(0xFFFDF8F5);
  static const Color peach = Color(0xFFFFE5D9);
  static const Color purple = Color(0xFF7B61C9);
  static const Color purpleLight = Color(0xFFF0EBFF);
  static const Color teal = Color(0xFF00897B);
  static const Color tealLight = Color(0xFFE0F2F1);
  static const Color pillBg = Color(0xFFF5F5F5);
  static const Color barBg = Color(0xFFEEEEEE);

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
