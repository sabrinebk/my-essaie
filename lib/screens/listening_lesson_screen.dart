import 'package:material_ui/material_ui.dart';

import '../models/learning.dart';
import '../services/audio_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class ListeningLessonScreen extends StatefulWidget {
  final LearningUnit unit;

  const ListeningLessonScreen({
    super.key,
    required this.unit,
  });

  @override
  State<ListeningLessonScreen> createState() =>
      _ListeningLessonScreenState();
}

class _ListeningLessonScreenState
    extends State<ListeningLessonScreen> {
  int currentSentence = 0;

  bool vocabularyOpen = true;
  bool textOpen = false;

  @override
  void dispose() {
    AudioService.instance.stopPlayback();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = widget.unit;
    final sentences = unit.passageSentences;

    return Scaffold(
      backgroundColor: AppColors.warmBackground,

      appBar: AppBar(
        title: const Text("Leçon d'écoute"),
        backgroundColor: AppColors.warmBackground,
        elevation: 0,
      ),

      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          20,
          8,
          20,
          30,
        ),

        children: [
          // ==========================================================
          // UNIT HEADER
          // ==========================================================

          Container(
            padding: const EdgeInsets.all(20),

            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.circular(20),

              border: Border.all(
                color: AppColors.border.withValues(
                  alpha: 0.6,
                ),
              ),
            ),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Unité ${unit.number}',
                  style:
                      AppTextStyles.label.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  unit.passageTitle,
                  style: AppTextStyles.h2.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  unit.subtitle,
                  style:
                      AppTextStyles.bodySecondary,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ==========================================================
          // LISTENING PLAYER
          // ==========================================================

          Container(
            padding: const EdgeInsets.all(20),

            decoration: BoxDecoration(
              color: AppColors.purpleLight,
              borderRadius:
                  BorderRadius.circular(20),
            ),

            child: Column(
              children: [
                const Icon(
                  Icons.headphones,
                  size: 70,
                  color: AppColors.purple,
                ),

                const SizedBox(height: 10),

                Text(
                  'Écoute la phrase',
                  style:
                      AppTextStyles.h2.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  sentences.isEmpty
                      ? unit.passage
                      : sentences[currentSentence],
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 17,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 18),

                // ----------------------------------------------------
                // PLAY
                // ----------------------------------------------------

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        AppColors.purple,
                    foregroundColor:
                        Colors.white,
                  ),

                  icon: const Icon(
                    Icons.play_arrow,
                  ),

                  label: const Text(
                    'Écouter',
                  ),

                  onPressed: () {
                    AudioService.instance
                        .speakCached(
                      sentences.isEmpty
                          ? unit.passage
                          : sentences[
                              currentSentence],
                    );
                  },
                ),

                const SizedBox(height: 8),

                // ----------------------------------------------------
                // SLOW
                // ----------------------------------------------------

                OutlinedButton.icon(
                  icon: const Icon(
                    Icons.slow_motion_video,
                  ),

                  label: const Text(
                    'Écouter lentement',
                  ),

                  onPressed: () {
                    AudioService.instance
                        .speakLocal(
                      sentences.isEmpty
                          ? unit.passage
                          : sentences[
                              currentSentence],
                      slow: true,
                    );
                  },
                ),

                const SizedBox(height: 12),

                // ----------------------------------------------------
                // SENTENCE NAVIGATION
                // ----------------------------------------------------

                if (sentences.isNotEmpty)
                  Row(
                    children: [
                      IconButton(
                        onPressed:
                            currentSentence > 0
                                ? () {
                                    setState(() {
                                      currentSentence--;
                                    });
                                  }
                                : null,
                        icon: const Icon(
                          Icons.arrow_back,
                        ),
                      ),

                      Expanded(
                        child: Center(
                          child: Text(
                            '${currentSentence + 1} / ${sentences.length}',
                            style:
                                AppTextStyles.label,
                          ),
                        ),
                      ),

                      IconButton(
                        onPressed:
                            currentSentence <
                                    sentences.length -
                                        1
                                ? () {
                                    setState(() {
                                      currentSentence++;
                                    });
                                  }
                                : null,
                        icon: const Icon(
                          Icons.arrow_forward,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ==========================================================
          // VOCABULARY
          // ==========================================================

          _SectionCard(
            title: 'Vocabulaire',
            icon: Icons.menu_book_outlined,
            open: vocabularyOpen,

            onTap: () {
              setState(() {
                vocabularyOpen =
                    !vocabularyOpen;
              });
            },

            child: Column(
              children: [
                for (final word in unit.vocab)
                  ListTile(
                    contentPadding:
                        EdgeInsets.zero,

                    leading: const CircleAvatar(
                      backgroundColor:
                          AppColors.peach,

                      child: Icon(
                        Icons.translate,
                        color:
                            AppColors.primary,
                      ),
                    ),

                    title: Text(
                      word.en,
                      style: AppTextStyles.label
                          .copyWith(
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),

                    subtitle: Text(
                      word.fr,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ==========================================================
          // FULL TEXT
          // ==========================================================

          _SectionCard(
            title: 'Texte complet',
            icon: Icons.article_outlined,
            open: textOpen,

            onTap: () {
              setState(() {
                textOpen = !textOpen;
              });
            },

            child: Text(
              unit.passage,
              style: AppTextStyles.body.copyWith(
                fontSize: 15,
                height: 1.6,
              ),
            ),
          ),

          const SizedBox(height: 18),

          // ==========================================================
          // WORD ORDER EXERCISE
          // ==========================================================

          Container(
            padding: const EdgeInsets.all(18),

            decoration: BoxDecoration(
              color: Colors.white,

              borderRadius:
                  BorderRadius.circular(18),

              border: Border.all(
                color: AppColors.border.withValues(
                  alpha: 0.6,
                ),
              ),
            ),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.swap_vert,
                      color: AppColors.primary,
                    ),

                    const SizedBox(width: 8),

                    Expanded(
                      child: Text(
                        'Remets les mots dans l\'ordre',
                        style: AppTextStyles.label
                            .copyWith(
                          fontSize: 16,
                          fontWeight:
                              FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                const Text(
                  'Écoute la phrase puis reconstruis-la '
                  'dans le bon ordre.',
                  style:
                      AppTextStyles.bodySecondary,
                ),

                const SizedBox(height: 14),

                for (final sentence
                    in unit.reorderSentences)
                  Container(
                    width: double.infinity,

                    margin:
                        const EdgeInsets.only(
                      bottom: 8,
                    ),

                    padding:
                        const EdgeInsets.all(12),

                    decoration: BoxDecoration(
                      color:
                          AppColors.warmBackground,

                      borderRadius:
                          BorderRadius.circular(12),
                    ),

                    child: Text(
                      sentence,
                      style:
                          AppTextStyles.label,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool open;
  final VoidCallback onTap;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.open,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius:
            BorderRadius.circular(18),

        border: Border.all(
          color: AppColors.border.withValues(
            alpha: 0.6,
          ),
        ),
      ),

      child: Column(
        children: [
          InkWell(
            borderRadius:
                BorderRadius.circular(18),

            onTap: onTap,

            child: Padding(
              padding:
                  const EdgeInsets.all(16),

              child: Row(
                children: [
                  Icon(
                    icon,
                    color:
                        AppColors.primary,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      title,
                      style:
                          AppTextStyles.label
                              .copyWith(
                        fontSize: 16,
                        fontWeight:
                            FontWeight.w800,
                      ),
                    ),
                  ),

                  Icon(
                    open
                        ? Icons
                            .keyboard_arrow_up
                        : Icons
                            .keyboard_arrow_down,
                  ),
                ],
              ),
            ),
          ),

          if (open)
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16,
              ),
              child: child,
            ),
        ],
      ),
    );
  }
}