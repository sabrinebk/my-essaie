import 'dart:ui';


import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

enum UnitStatus {
  current,
  locked,
  completed,
}

const Color _grammarColor = Color(0xFF7B61C9);
const Color _grammarBg = Color(0xFFF0EBFF);
const Color _vocabColor = Color(0xFF4A78C2);
const Color _vocabBg = Color(0xFFEAF2FF);

class UnitCard extends StatelessWidget {
  final String unitNumber;
  final String title;
  final String subtitle;
  final UnitStatus status;
  final VoidCallback? onContinue;
  final String buttonLabel;

  const UnitCard({
    super.key,
    required this.unitNumber,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.buttonLabel,
    this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final bool isCurrent = status == UnitStatus.current;
    final bool isLocked = status == UnitStatus.locked;
    final bool isCompleted = status == UnitStatus.completed;
    final bool isAccessible = !isLocked;

    final Color mainColor = isCompleted
        ? AppColors.success
        : AppColors.primary;

    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: isLocked ? 0.35 : 0,
        sigmaY: isLocked ? 0.35 : 0,
      ),
      child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDimensions.spaceM),
      padding: EdgeInsets.all(
        isCurrent ? AppDimensions.paddingSmall : AppDimensions.spaceM,
      ),
      decoration: BoxDecoration(
        color: isLocked ? AppColors.lockedBg : AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(
          color: isCurrent
              ? AppColors.primary
              : isCompleted
                  ? AppColors.success
                  : AppColors.border,
          width: isCurrent ? 1.8 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isCurrent ? 0.06 : 0.025),
            blurRadius: isCurrent ? 12 : 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                unitNumber,
                style: AppTextStyles.label.copyWith(
                  fontSize: isCurrent ? 12 : 10,
                  color: isLocked
                      ? AppColors.lockedText
                      : mainColor,
                ),
              ),
              const SizedBox(width: 9),

              if (isCurrent || isCompleted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: mainColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isCompleted ? 'Terminée' : 'En cours',
                    style: AppTextStyles.badge.copyWith(
                      color: AppColors.surface,
                      fontSize: 10,
                    ),
                  ),
                ),

              const Spacer(),

              Container(
                width: isCurrent ? 52 : 43,
                height: isCurrent ? 52 : 43,
                decoration: BoxDecoration(
                  color: isLocked
                      ? AppColors.inputFill
                      : isCompleted
                          ? AppColors.success.withValues(alpha: 0.12)
                          : AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLocked
                      ? Icons.lock_outline_rounded
                      : isCompleted
                          ? Icons.check_circle_outline_rounded
                          : Icons.coffee_rounded,
                  color: isLocked ? AppColors.lockedText : mainColor,
                  size: isCurrent ? 28 : 23,
                ),
              ),
            ],
          ),

          SizedBox(
            height: isCurrent
                ? AppDimensions.spaceM
                : AppDimensions.spaceS,
          ),

          Text(
            title,
            style: AppTextStyles.h2.copyWith(
              fontSize: isCurrent ? 20 : 16,
              color: isLocked
                  ? AppColors.lockedText
                  : AppColors.textPrimary,
            ),
          ),

          const SizedBox(height: AppDimensions.spaceS),

          Text(
            subtitle,
            style: AppTextStyles.bodySecondary.copyWith(
              fontSize: isCurrent ? 13 : 11,
              color: isLocked
                  ? AppColors.textHint
                  : AppColors.textSecondary,
            ),
          ),

          if (isCurrent) ...[
            const SizedBox(height: AppDimensions.spaceM),
            Wrap(
              spacing: AppDimensions.spaceS,
              runSpacing: 9,
              children: [
                _buildActivityTag(
                  text: 'Grammaire',
                  icon: Icons.menu_book_rounded,
                  color: _grammarColor,
                  background: _grammarBg,
                ),
                _buildActivityTag(
                  text: 'Vocabulaire',
                  icon: Icons.translate_rounded,
                  color: _vocabColor,
                  background: _vocabBg,
                ),
                _buildActivityTag(
                  text: 'Écoute',
                  icon: Icons.headphones_rounded,
                  color: AppColors.primary,
                  background: AppColors.primaryLight,
                ),
                _buildActivityTag(
                  text: 'Shadowing',
                  icon: Icons.mic_rounded,
                  color: AppColors.textSecondary,
                  background: AppColors.inputFill,
                ),
                _buildActivityTag(
                  text: 'Quiz',
                  icon: Icons.help_rounded,
                  color: AppColors.textSecondary,
                  background: AppColors.inputFill,
                ),
              ],
            ),
          ],

          if (isAccessible) ...[
            const SizedBox(height: AppDimensions.spaceL),
            SizedBox(
              width: double.infinity,
              height: AppDimensions.buttonHeight,
              child: ElevatedButton(
                onPressed: onContinue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: mainColor,
                  foregroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppDimensions.buttonBorderRadius,
                    ),
                  ),
                ),
                child: Text(
                  isCompleted ? 'Réviser cette unité' : buttonLabel,
                  style: AppTextStyles.button,
                ),
              ),
            ),
          ],
        ],
      ),
    ));
  }

  Widget _buildActivityTag({
    required String text,
    required IconData icon,
    required Color color,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(13),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTextStyles.label.copyWith(
              fontSize: 11.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
