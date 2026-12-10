import 'dart:ui';


import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import '../models/module_model.dart';

class ModuleCard extends StatelessWidget {
  final ModuleModel module;
  final int index;
  final bool isCompleted;
  final bool isCurrent;
  final bool isLocked;
  final bool canStart;
  final VoidCallback onStart;

  const ModuleCard({
    super.key,
    required this.module,
    required this.index,
    required this.isCompleted,
    required this.isCurrent,
    required this.isLocked,
    this.canStart = false,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final bool showStartButton = canStart;

    final Color bgColor =
        isLocked && !showStartButton
            ? AppColors.lockedBg
            : AppColors.surface;

    final Color titleColor =
        isLocked && !showStartButton
            ? AppColors.lockedText
            : AppColors.textPrimary;

    IconData icon = Icons.menu_book_rounded;
    Color iconColor = Colors.blue;
    Color iconBg = Colors.blue.withValues(alpha: 0.1);

    if (module.type == 'vocabulary') {
      icon = Icons.translate_rounded;
      iconColor = Colors.teal;
      iconBg = Colors.teal.withValues(alpha: 0.1);
    } else if (module.type == 'listening') {
      icon = Icons.headphones_rounded;
      iconColor = Colors.purple;
      iconBg = Colors.purple.withValues(alpha: 0.1);
    } else if (module.type == 'speaking' ||
        module.type == 'shadowing') {
      icon = Icons.mic_rounded;
      iconColor = AppColors.primary;
      iconBg = AppColors.primaryLight;
    }

    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: isLocked ? 0.35 : 0,
        sigmaY: isLocked ? 0.35 : 0,
      ),
      child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(
        bottom: AppDimensions.paddingSmall,
      ),
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(
          AppDimensions.borderRadius,
        ),
        border: isCurrent
            ? Border.all(
                color: AppColors.primary.withValues(alpha: 0.5),
                width: 1.5,
              )
            : null,
        boxShadow: isLocked && !showStartButton
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isLocked && !showStartButton
                      ? Colors.transparent
                      : iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isLocked && !showStartButton
                      ? AppColors.lockedText
                      : iconColor,
                  size: 22,
                ),
              ),
              const SizedBox(
                width: AppDimensions.paddingSmall,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Module ${index + 1}. ${_getTypeName(module.type)}',
                            style: AppTextStyles.label.copyWith(
                              fontSize: 11,
                              color: titleColor,
                            ),
                          ),
                        ),
                        if (isCurrent) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'À SUIVRE',
                              style: AppTextStyles.badge.copyWith(
                                color: AppColors.surface,
                                fontSize: 8,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      module.title,
                      style: AppTextStyles.h2.copyWith(
                        fontSize: 16,
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (isCompleted)
                const Icon(
                  Icons.check_circle,
                  color: AppColors.success,
                  size: 30,
                )
              else if (isLocked && !showStartButton)
                const Icon(
                  Icons.lock_outline,
                  color: AppColors.lockedText,
                  size: 24,
                ),
            ],
          ),

          if (showStartButton) ...[
            const SizedBox(height: AppDimensions.spaceM),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Durée estimée : ${module.duration} • ${_getTypeName(module.type)}',
                          style: AppTextStyles.bodySecondary.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    onPressed: onStart,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppDimensions.buttonBorderRadius,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      isCompleted ? 'Réviser' : 'Commencer',
                      style: AppTextStyles.button.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ));
  }

  String _getTypeName(String type) {
    switch (type.trim().toLowerCase()) {
      case 'grammar':
        return 'Grammaire';
      case 'vocabulary':
        return 'Vocabulaire';
      case 'listening':
        return 'Écoute';
      case 'speaking':
      case 'shadowing':
        return 'Shadowing';
      default:
        return 'Cours';
    }
  }
}
