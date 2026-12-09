import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';

class LessonScreen extends StatefulWidget {
  final String levelId;
  final String unitId;
  final String moduleId;
  final String moduleTitle;
  final String moduleType;

  const LessonScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    required this.moduleType,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int _currentIndex = 0;
  int? _selectedOption;
  bool _answered = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.moduleTitle,
          style: AppTextStyles.h2.copyWith(fontSize: 16),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('levels')
              .doc(widget.levelId)
              .collection('units')
              .doc(widget.unitId)
              .collection('modules')
              .doc(widget.moduleId)
              .get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Erreur : ${snapshot.error}',
                  style: const TextStyle(color: AppColors.error),
                ),
              );
            }
            if (!snapshot.hasData || snapshot.data!.data() == null) {
              return const Center(child: Text('Module introuvable'));
            }

            final data = snapshot.data!.data() as Map<String, dynamic>;
            final content = (data['content'] as List<dynamic>?) ?? [];

            if (content.isEmpty) return _buildEmptyContent();
            if (_currentIndex >= content.length) return _buildFinished();

            final item = content[_currentIndex] as Map<String, dynamic>;
            final type = (item['type'] ?? 'explanation').toString();

            return Column(
              children: [
                _buildProgressBar(content.length),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppDimensions.spaceL),
                    child: type == 'qcm' ? _buildQcm(item) : _buildExplanation(item),
                  ),
                ),
                _buildFooter(content.length, type),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── BARRE DE PROGRESSION ──
  Widget _buildProgressBar(int total) {
    final value = total == 0 ? 0.0 : (_currentIndex / total);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.spaceL, 
            vertical: AppDimensions.spaceS
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Étape ${_currentIndex + 1} / $total',
                style: AppTextStyles.bodySecondary.copyWith(fontSize: 12),
              ),
              Text(
                '${(value * 100).round()}%',
                style: AppTextStyles.label.copyWith(color: AppColors.primary),
              ),
            ],
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            backgroundColor: AppColors.inputFill,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }

  // ── CONTENU : EXPLICATION ──
  Widget _buildExplanation(Map<String, dynamic> item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lightbulb_rounded, color: AppColors.primary, size: 32),
        const SizedBox(height: AppDimensions.paddingSmall),
        Text(
          item['title'] ?? 'Explication',
          style: AppTextStyles.h2.copyWith(fontSize: 20),
        ),
        const SizedBox(height: AppDimensions.paddingSmall),
        Text(
          item['text'] ?? '',
          style: AppTextStyles.bodySecondary.copyWith(fontSize: 15, height: 1.6),
        ),
      ],
    );
  }

  // ── CONTENU : QCM ──
  Widget _buildQcm(Map<String, dynamic> item) {
    final options = (item['options'] as List<dynamic>?) ?? [];
    final correct = item['correctIndex'] ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.help_outline_rounded, color: AppColors.primary, size: 32),
        const SizedBox(height: AppDimensions.paddingSmall),
        Text(
          item['question'] ?? 'Question',
          style: AppTextStyles.h2.copyWith(fontSize: 18),
        ),
        const SizedBox(height: AppDimensions.spaceL),
        ...options.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value.toString();
          final isSelected = _selectedOption == i;
          final isCorrect = i == correct;
          final showResult = _answered && isSelected;

          Color bg = AppColors.surface;
          Color border = AppColors.border;
          
          if (showResult) {
            bg = isCorrect ? AppColors.successLight : AppColors.error.withValues(alpha: 0.1);
            border = isCorrect ? AppColors.success : AppColors.error;
          } else if (_answered && isCorrect) {
            border = AppColors.success;
          }

          return GestureDetector(
            onTap: _answered
                ? null
                : () {
                    setState(() {
                      _selectedOption = i;
                      _answered = true;
                    });
                  },
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppDimensions.spaceS),
              padding: const EdgeInsets.all(AppDimensions.paddingSmall),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border, width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        String.fromCharCode(65 + i),
                        style: AppTextStyles.label.copyWith(color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDimensions.spaceS),
                  Expanded(
                    child: Text(
                      label,
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (showResult)
                    Icon(
                      isCorrect ? Icons.check_circle : Icons.cancel,
                      color: isCorrect ? AppColors.success : AppColors.error,
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ── BOUTON SUIVANT / TERMINER ──
  Widget _buildFooter(int total, String type) {
    final canNext = type != 'qcm' || _answered;
    return Padding(
      padding: const EdgeInsets.all(AppDimensions.spaceL),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: canNext
              ? () {
                  setState(() {
                    _currentIndex++;
                    _selectedOption = null;
                    _answered = false;
                  });
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 0,
          ),
          child: Text(
            _currentIndex == total - 1 ? 'Terminer' : 'Suivant',
            style: AppTextStyles.button.copyWith(fontSize: 15),
          ),
        ),
      ),
    );
  }

  // ── ÉCRAN DE FIN ──
  Widget _buildFinished() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.celebration_rounded, color: AppColors.primary, size: 80),
            const SizedBox(height: AppDimensions.spaceL),
            Text(
              '🎉 Module terminé !',
              style: AppTextStyles.h1.copyWith(fontSize: 24),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.paddingSmall),
            Text(
              'Bravo, tu as fini "${widget.moduleTitle}"',
              style: AppTextStyles.bodySecondary.copyWith(fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text('Retour aux modules', style: AppTextStyles.button.copyWith(fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── ÉCRAN VIDE (EN ATTENTE DE CONTENU) ──
  Widget _buildEmptyContent() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.paddingLarge),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction_rounded, color: AppColors.primary, size: 64),
            const SizedBox(height: AppDimensions.spaceM),
            Text(
              widget.moduleTitle,
              style: AppTextStyles.h2.copyWith(fontSize: 20),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.spaceS),
            Text(
              'Ce module est prêt. Le contenu pédagogique sera bientôt disponible.',
              style: AppTextStyles.bodySecondary.copyWith(fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text('Retour', style: AppTextStyles.button.copyWith(fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}