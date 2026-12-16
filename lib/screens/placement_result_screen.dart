import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants.dart';
import '../models/placement_result.dart';
import '../services/ai_feedback_service.dart';
import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import '../main.dart' show AuthGate;

const Map<String, String> _levelNames = {
  'A1': 'Les bases',
  'A2': 'Élémentaire',
  'B1': 'Intermédiaire',
  'B2': 'Intermédiaire avancé',
  'C1': 'Avancé',
  'C2': 'Maîtrise',
};

const Map<String, String> _levelDescriptions = {
  'A1': 'Super départ ! Tu vas construire des bases solides : salutations, '
      'présentations et phrases du quotidien.',
  'A2': 'Bien joué ! Tu comprends déjà les situations simples. On va enrichir '
      'ton vocabulaire et tes conversations.',
  'B1': 'Très bon niveau ! Tu te débrouilles dans la plupart des situations. '
      'Place à la fluidité et aux nuances.',
  'B2': 'Impressionnant ! Tu communiques avec aisance. On va affiner ta '
      'précision et ton vocabulaire avancé.',
  'C1': 'Excellent ! Tu maîtrises l\'anglais de façon autonome. On va viser '
      'l\'expression naturelle et subtile.',
  'C2': 'Niveau expert ! On va peaufiner chaque nuance.',
};

/// Résultat du test de niveau : niveau, score, XP et détail des réponses
/// avec correction. « Accéder au tableau de bord » enregistre le niveau (AuthGate
/// affiche alors l'application).
class PlacementResultView extends StatefulWidget {
  final String level;
  final List<PlacementAnswer> answers;

  const PlacementResultView({
    super.key,
    required this.level,
    required this.answers,
  });

  @override
  State<PlacementResultView> createState() => _PlacementResultViewState();
}

class _PlacementResultViewState extends State<PlacementResultView> {
  bool _isSaving = false;
  bool _showAll = false;

  final Map<int, String> _aiTexts = {};
  final Set<int> _aiLoading = {};

  int get _correct => widget.answers.where((a) => a.isCorrect).length;

  int get _total => widget.answers.length;

  int get _percentage => _total == 0 ? 0 : (_correct * 100 / _total).round();

  int get _xp => _correct * kXpPerCorrect;

  /// 4 points clés : erreurs d'abord, puis bonnes réponses.
  List<int> get _highlights {
    final wrong = <int>[];
    final right = <int>[];

    for (var i = 0; i < widget.answers.length; i++) {
      (widget.answers[i].isCorrect ? right : wrong).add(i);
    }

    return [...wrong, ...right].take(4).toList()..sort();
  }

  Future<void> _saveAndContinue() async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('Utilisateur non connecté.');
      }

      final profileRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      // IMPORTANT : le clic sur « Voir mon parcours » n'est pas une nouvelle
      // soumission du test. On vérifie d'abord si le placement est déjà validé.
      // Si oui, on réutilise le résultat sauvegardé et on ne rappelle PAS l'API.
      var profileSnapshot = await profileRef.get(
        const GetOptions(source: Source.server),
      );
      var profileData = profileSnapshot.data() ?? <String, dynamic>{};
      var placementCompleted = profileData['placementCompleted'] == true;

      if (!placementCompleted) {
        final saved = await ApiService.instance.recordPlacement(
          answers: widget.answers.map((answer) => {
            'question_id': answer.question.id,
            'level': answer.question.level,
            'correct': answer.isCorrect,
          }).toList(),
        );

        final serverLevel = saved['level']?.toString().trim().toUpperCase();
        if (serverLevel == null || !kLevels.contains(serverLevel)) {
          throw Exception(
            'Le serveur a retourné un niveau invalide : ${saved['level']}',
          );
        }

        // L'API enregistre déjà le résultat, le niveau, placementCompleted
        // et les XP dans Firestore. On attend cette écriture serveur ;
        // surtout, on ne réenregistre pas un second résultat côté Flutter.
        profileSnapshot = await profileRef.get(
          const GetOptions(source: Source.server),
        );
        profileData = profileSnapshot.data() ?? <String, dynamic>{};
        placementCompleted = profileData['placementCompleted'] == true;

        if (!placementCompleted) {
          throw Exception(
            'Le résultat a été envoyé, mais le profil n’est pas encore validé. '
            'Vérifie la connexion au backend et à Firestore.',
          );
        }
      }

      // Le test est déjà enregistré : le bouton sert uniquement à ouvrir
      // de nouveau la porte d'authentification, qui affiche le dashboard.
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const AuthGate(),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('ERREUR OUVERTURE DU PARCOURS: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible d’ouvrir ton parcours : $error'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _askAi(int index) async {
    if (_aiLoading.contains(index)) return;

    final answer = widget.answers[index];

    setState(() => _aiLoading.add(index));

    try {
      final text = await AiFeedbackService.instance.explain(
        level: answer.question.level,
        exerciseType: 'quiz',
        question: answer.question.prompt,
        userAnswer: answer.selectedText,
        correctAnswer: answer.question.correctAnswer,
        topic: answer.question.topic.isEmpty ? null : answer.question.topic,
      );

      if (!mounted) return;

      setState(() {
        _aiTexts[index] = text;
        _aiLoading.remove(index);
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _aiLoading.remove(index));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Explication indisponible : $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);
    final indexes = _showAll
        ? List<int>.generate(widget.answers.length, (i) => i)
        : _highlights;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppDimensions.padding),
                children: [
                  _buildHeader(c),
                  const SizedBox(height: AppDimensions.spaceL),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Détail des réponses',
                        style: AppTextStyles.h2.copyWith(
                          fontSize: 20,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        _showAll
                            ? '${widget.answers.length} questions'
                            : '${indexes.length} points clés',
                        style: AppTextStyles.bodySecondary.copyWith(
                          fontSize: 12,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.spaceM),
                  for (final i in indexes) _buildAnswerCard(c, i),
                  if (widget.answers.length > 4)
                    TextButton(
                      onPressed: () => setState(() => _showAll = !_showAll),
                      child: Text(
                        _showAll
                            ? 'Voir seulement les points clés'
                            : 'Voir toutes les réponses (${widget.answers.length})',
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.padding,
                AppDimensions.spaceS,
                AppDimensions.padding,
                AppDimensions.spaceM,
              ),
              child: Column(
                children: [
                  AppButton(
                    text: _isSaving ? 'Enregistrement...' : 'Voir mon parcours',
                    trailingIcon: _isSaving ? null : Icons.arrow_forward,
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : _saveAndContinue,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppPalette c) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.padding),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: c.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text('TEST TERMINÉ !', style: AppTextStyles.badge),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(10),
            child: Image.asset(
              'assets/images/fox_logo_without_background.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
              const Icon(Icons.emoji_events, color: Colors.white, size: 44),
            ),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Text(
            'Niveau ${widget.level} : ${_levelNames[widget.level] ?? ''}',
            textAlign: TextAlign.center,
            style: AppTextStyles.h2.copyWith(
              fontSize: 24,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Text(
            _levelDescriptions[widget.level] ??
                'Ton parcours est maintenant personnalisé !',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySecondary.copyWith(
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceM),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  label: 'SCORE',
                  value: '$_percentage%',
                  detail: '($_correct/$_total)',
                ),
              ),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: _StatBox(
                  label: 'XP GAGNÉS',
                  value: '+$_xp',
                  detail: 'XP',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnswerCard(AppPalette c, int index) {
    final answer = widget.answers[index];
    final question = answer.question;
    final ok = answer.isCorrect;
    final color = ok ? AppColors.success : AppColors.error;

    final topic = question.topic.isEmpty
        ? 'Niveau ${question.level}'
        : '${question.topic[0].toUpperCase()}${question.topic.substring(1)}';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDimensions.paddingSmall),
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ok ? Icons.check_circle : Icons.cancel, color: color),
              const SizedBox(width: AppDimensions.spaceS),
              Expanded(
                child: Text(
                  'Question ${index + 1} · $topic',
                  style: AppTextStyles.label.copyWith(
                    fontSize: 13,
                    color: c.textPrimary,
                  ),
                ),
              ),
              Text(
                ok ? '+$kXpPerCorrect XP' : 'À revoir',
                style: AppTextStyles.label.copyWith(
                  fontSize: 12,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Text(
            question.prompt,
            style: AppTextStyles.body.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppDimensions.spaceS),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppDimensions.spaceM),
            decoration: BoxDecoration(
              color: c.inputFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ok)
                  Text(
                    'Ta réponse : « ${answer.selectedText} »',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.success,
                    ),
                  )
                else ...[
                  Text.rich(
                    TextSpan(
                      style: AppTextStyles.bodySecondary.copyWith(
                        color: c.textSecondary,
                      ),
                      children: [
                        const TextSpan(text: 'Choisi : '),
                        TextSpan(
                          text: answer.selectedText,
                          style: const TextStyle(
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Correction : « ${question.correctAnswer} »',
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                ],
                if (question.topic.isNotEmpty) ...[
                  const SizedBox(height: AppDimensions.spaceS),
                  Text(
                    ok
                        ? 'Notion maîtrisée : ${question.topic}'
                        : 'Notion à revoir : ${question.topic}',
                    style: AppTextStyles.bodySecondary.copyWith(
                      color: c.textPrimary,
                    ),
                  ),
                ],
                if (_aiTexts[index] != null) ...[
                  const SizedBox(height: AppDimensions.spaceS),
                  Text(
                    _aiTexts[index]!,
                    style: AppTextStyles.bodySecondary.copyWith(
                      color: c.textPrimary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!ok && kApiConfigured && _aiTexts[index] == null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _aiLoading.contains(index)
                    ? null
                    : () => _askAi(index),
                icon: _aiLoading.contains(index)
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Explication de l\'IA'),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  final String detail;

  const _StatBox({
    required this.label,
    required this.value,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.primaryLight,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: AppTextStyles.badge.copyWith(
              fontSize: 11,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTextStyles.h2.copyWith(
              fontSize: 26,
              color: AppColors.primary,
            ),
          ),
          Text(
            detail,
            style: AppTextStyles.bodySecondary.copyWith(
              fontSize: 12,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
