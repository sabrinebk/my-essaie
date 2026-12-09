import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/vocabulary_lesson.dart';
import 'api_service.dart';

/// Loads the common vocabulary lesson, then overlays private adaptive exercises.
class VocabularyService {
  VocabularyService._();

  static final instance = VocabularyService._();
  static const _localAsset = 'assets/data/vocabulary_content.json';

  Map<String, dynamic>? _localCache;

  Future<VocabularyLesson> loadLesson({
    required String levelId,
    required String unitId,
    required String moduleId,
    required String title,
  }) async {
    Map<String, dynamic>? sharedContent;

    // 1. Shared Firestore cache (same document for every learner at this module).
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('levels')
          .doc(levelId)
          .collection('units')
          .doc(unitId)
          .collection('modules')
          .doc(moduleId)
          .get();

      final raw = snapshot.data()?['content'];
      if (raw is Map) {
        sharedContent = Map<String, dynamic>.from(raw);
      }
    } catch (error) {
      debugPrint('VOCABULAIRE : lecture Firestore impossible ($error)');
    }

    // 2. If no usable shared cache exists, request the backend job.
    if (VocabularyLesson.tryParse(sharedContent ?? const {}) == null) {
      try {
        sharedContent = await ApiService.instance.generateLesson(
          level: levelId == 'C2' ? 'C1' : levelId,
          unitId: unitId,
          moduleId: moduleId,
          moduleType: 'vocabulary',
          topic: title,
        );
      } catch (error) {
        debugPrint('VOCABULAIRE : leçon distante indisponible ($error)');
      }
    }

    // 3. A bundled lesson is an offline fallback, not the shared generation cache.
    if (VocabularyLesson.tryParse(sharedContent ?? const {}) == null) {
      final local = await _loadLocal(moduleId);
      if (local != null) return local;
      throw ApiException('Le contenu de vocabulaire est indisponible. Réessaie plus tard.');
    }

    // 4. Personalized practice is private to the signed-in learner.
    // Failure or timeout falls back to the common reference exercises.
    try {
      final personalized = await ApiService.instance.generatePersonalizedExercises(
        level: levelId == 'C2' ? 'C1' : levelId,
        unitId: unitId,
        moduleId: moduleId,
        moduleType: 'vocabulary',
        topic: title,
        lesson: sharedContent!,
      );

      final exercises = personalized?['exercises'];
      if (exercises is List && exercises.isNotEmpty) {
        sharedContent = {
          ...sharedContent,
          'exercises': exercises,
        };
      }
    } catch (error) {
      debugPrint('VOCABULAIRE : exercices personnalisés indisponibles ($error)');
    }

    final lesson = VocabularyLesson.tryParse(sharedContent!);
    if (lesson == null) {
      throw ApiException('La leçon de vocabulaire reçue est invalide.');
    }
    return lesson;
  }

  /// true if the module was already completed (prevents duplicate XP).
  Future<bool> isModuleCompleted({
    required String levelId,
    required String unitId,
    required String moduleId,
  }) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('levels')
          .doc(levelId)
          .collection('units')
          .doc(unitId)
          .collection('modules')
          .doc(moduleId)
          .get();

      return snapshot.data()?['isCompleted'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<VocabularyLesson?> _loadLocal(String moduleId) async {
    try {
      _localCache ??= json.decode(
        await rootBundle.loadString(_localAsset),
      ) as Map<String, dynamic>;

      final raw = _localCache![moduleId];
      if (raw is! Map) return null;

      return VocabularyLesson.tryParse(Map<String, dynamic>.from(raw));
    } catch (error) {
      debugPrint('VOCABULAIRE : contenu local indisponible ($error)');
      return null;
    }
  }
}
