import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

/// Couleurs qui s'adaptent au mode clair / sombre.
/// Usage : final c = AppPalette.of(context);  puis  c.surface, c.textPrimary…
/// Les couleurs de marque (primary, success, error) restent dans AppColors.
class AppPalette {
  final Color background;
  final Color surface;
  final Color inputFill;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color primaryLight;
  final Color successLight;

  const AppPalette._({
    required this.background,
    required this.surface,
    required this.inputFill,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.primaryLight,
    required this.successLight,
  });

  static const AppPalette light = AppPalette._(
    background: AppColors.background,
    surface: AppColors.surface,
    inputFill: AppColors.inputFill,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    border: AppColors.border,
    primaryLight: AppColors.primaryLight,
    successLight: AppColors.successLight,
  );

  static const AppPalette dark = AppPalette._(
    background: AppColorsDark.background,
    surface: AppColorsDark.surface,
    inputFill: AppColorsDark.inputFill,
    textPrimary: AppColorsDark.textPrimary,
    textSecondary: AppColorsDark.textSecondary,
    border: AppColorsDark.border,
    primaryLight: AppColorsDark.primaryLight,
    successLight: AppColorsDark.successLight,
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}
