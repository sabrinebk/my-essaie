
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../theme/app_colors.dart';
import '../core/app_strings.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';
import '../services/firestore_service.dart';
import 'unit_list_screen.dart';
import 'personal_vocabulary_screen.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final firestoreService = FirestoreService.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return Scaffold(
        body: Center(
          child: Text(s('notSignedIn')),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.padding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppDimensions.spaceM),

              Text(
                s('pathTitle'),
                style: AppTextStyles.label.copyWith(
                  color: AppColors.primary,
                  letterSpacing: 1.0,
                ),
              ),

              const SizedBox(height: AppDimensions.spaceS),

              Text(
                s('learn'),
                style: AppTextStyles.h1,
              ),

              const SizedBox(height: AppDimensions.spaceS),

              Text(
                s('learnSubtitle'),
                style: AppTextStyles.bodySecondary,
              ),

              const SizedBox(height: AppDimensions.spaceM),

              // Personal vocabulary notebook (local SQLite, scoped per account).
              Card(
                color: AppColors.surface,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.menu_book_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Mon vocabulaire'),
                  subtitle: const Text('Enregistre tes propres mots et traductions.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PersonalVocabularyScreen(),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: AppDimensions.spaceM),

              // CURRENT USER LEVEL
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: firestoreService.watchUserProfile(uid),
                builder: (context, userSnapshot) {
                  String? currentLevel;

                  if (userSnapshot.hasData &&
                      userSnapshot.data!.exists) {
                    final userData = userSnapshot.data!.data();

                    currentLevel = userData?['level'] as String?;
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (currentLevel != null &&
                          currentLevel.isNotEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(
                            AppDimensions.spaceM,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.borderRadius,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.emoji_events_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s('levelNow', args: {'level': currentLevel}),
                                  style: AppTextStyles.h2.copyWith(
                                    color: AppColors.primary,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const SizedBox.shrink(),

                      const SizedBox(height: AppDimensions.spaceXL),

                      // ALL LEVELS
                      FutureBuilder<List<Map<String, dynamic>>>(
                        future: firestoreService.getLevelsWithAccess(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            );
                          }

                          if (snapshot.hasError) {
                            return Text(
                              s('loadError', args: {'error': snapshot.error.toString()}),
                              style: AppTextStyles.bodySecondary.copyWith(
                                color: AppColors.error,
                              ),
                            );
                          }

                          if (!snapshot.hasData || snapshot.data!.isEmpty) {
                            return Text(
                              s('noLevels'),
                              style: AppTextStyles.bodySecondary,
                            );
                          }

                          final levels = snapshot.data!;

                          final alignments = [
                            const Alignment(-0.7, -0.85),
                            const Alignment(0.5, -0.55),
                            const Alignment(-0.4, -0.15),
                            const Alignment(0.6, 0.15),
                            const Alignment(-0.6, 0.55),
                            const Alignment(0.5, 0.85),
                          ];

                          const mapHeight = 600.0;

                          return SizedBox(
                            height: mapHeight,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: LevelMapPainter(),
                                  ),
                                ),

                                ...levels.asMap().entries.map((entry) {
                                  final index = entry.key;
                                  final levelData = entry.value;
                                  final levelDocumentId = levelData['id'] as String;
                                  final levelId = levelDocumentId.toUpperCase();
                                  final levelName = levelData['name']?.toString() ?? levelId;
                                  final bool isLocked = levelData['isLocked'] == true;

                                  
                                  final bool isCurrent =
                                      currentLevel?.toUpperCase() ==
                                          levelId;

                                  final alignment =
                                      index < alignments.length
                                          ? alignments[index]
                                          : Alignment.center;

                                  return Align(
                                    alignment: alignment,
                                    child: GestureDetector(
                                      onTap: () {
                                        if (isLocked) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(s('levelLocked'))),
                                          );
                                          return;
                                        }
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => UnitListScreen(
                                              levelId: levelDocumentId,
                                              levelName: levelName,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ImageFiltered(
                                            imageFilter: ImageFilter.blur(
                                              sigmaX: isLocked ? 0.35 : 0,
                                              sigmaY: isLocked ? 0.35 : 0,
                                            ),
                                            child: Container(
                                            width: 80,
                                            height: 80,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.surface,
                                              border: Border.all(
                                                color: isCurrent
                                                    ? AppColors.success
                                                    : AppColors.primary,
                                                width: isCurrent ? 5 : 3,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppColors.primary
                                                      .withValues(
                                                    alpha: 0.2,
                                                  ),
                                                  blurRadius: 15,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                            ),
                                            child: Center(
                                              child: Column(
                                                mainAxisSize:
                                                    MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    levelId,
                                                    style: AppTextStyles.h2
                                                        .copyWith(
                                                      color: AppColors
                                                          .textPrimary,
                                                    ),
                                                  ),
                                                  Icon(
                                                    isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                                                    size: 14,
                                                    color: isLocked ? AppColors.lockedText : AppColors.success,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          ),

                                          if (isCurrent) ...[
                                            const SizedBox(height: 5),
                                            Container(
                                              padding:
                                                  const EdgeInsets
                                                      .symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.success,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  12,
                                                ),
                                              ),
                                              child: Text(
                                                s('yourLevelBadge'),
                                                style: AppTextStyles.badge
                                                    .copyWith(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: AppDimensions.spaceXL),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// LEVEL MAP PAINTER
// ==========================================

class LevelMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.3)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;

    void drawPath(
      Offset start,
      Offset end,
      Offset control,
    ) {
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(
          control.dx,
          control.dy,
          end.dx,
          end.dy,
        );

      final dashPath = _dashPath(
        path,
        dashWidth: 4,
        dashSpace: 4,
      );

      canvas.drawPath(dashPath, paint);
      _drawArrow(canvas, end, path);
    }

    drawPath(
      Offset(w * 0.25, h * 0.08),
      Offset(w * 0.65, h * 0.22),
      Offset(w * 0.5, h * 0.1),
    );

    drawPath(
      Offset(w * 0.55, h * 0.3),
      Offset(w * 0.35, h * 0.45),
      Offset(w * 0.4, h * 0.35),
    );

    drawPath(
      Offset(w * 0.5, h * 0.5),
      Offset(w * 0.7, h * 0.65),
      Offset(w * 0.65, h * 0.55),
    );

    drawPath(
      Offset(w * 0.6, h * 0.72),
      Offset(w * 0.3, h * 0.85),
      Offset(w * 0.45, h * 0.75),
    );

    drawPath(
      Offset(w * 0.45, h * 0.9),
      Offset(w * 0.65, h * 0.95),
      Offset(w * 0.55, h * 0.92),
    );
  }

  Path _dashPath(
    Path source, {
    required double dashWidth,
    required double dashSpace,
  }) {
    final Path dest = Path();

    for (final PathMetric metric in source.computeMetrics()) {
      double distance = 0;

      while (distance < metric.length) {
        dest.addPath(
          metric.extractPath(
            distance,
            (distance + dashWidth).clamp(0.0, metric.length),
          ),
          Offset.zero,
        );

        distance += dashWidth + dashSpace;
      }
    }

    return dest;
  }

  void _drawArrow(
    Canvas canvas,
    Offset point,
    Path path,
  ) {
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;

    final metric = path.computeMetrics().first;
    final tangent = metric.getTangentForOffset(metric.length)!;

    final arrowPath = Path()
      ..moveTo(0, -5)
      ..lineTo(10, 0)
      ..lineTo(0, 5)
      ..close();

    canvas.save();
    canvas.translate(point.dx, point.dy);
    canvas.rotate(tangent.angle);
    canvas.drawPath(arrowPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LevelMapPainter oldDelegate) {
    return false;
  }
}
