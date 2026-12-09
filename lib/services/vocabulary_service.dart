import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/vocabulary_lesson.dart';
import 'api_service.dart';

/// Charge une leçon de vocabulaire.
///
/// Ordre de recherche :
/// 1. Firestore : levels/{level}/units/{unit}/modules/{module}.content
/// 2. Contenu local : assets/data/vocabulary_content.json (hors-ligne)
/// 3. Génération IA (backend POST /generate-lesson), puis mise en cache Firestore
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
    final moduleRef = FirebaseFirestore.instance
        .collection('levels')
        .doc(levelId)
        .collection('units')
        .doc(unitId)
        .collection('modules')
        .doc(moduleId);

    // 1. Firestore
    try {
      final snapshot = await moduleRef.get();
      final content = snapshot.data()?['content'];

      if (content is Map) {
        final lesson = VocabularyLesson.tryParse(
          Map<String, dynamic>.from(content),
        );

        if (lesson != null) return lesson;
      }
    } catch (error) {
      debugPrint('VOCABULAIRE : lecture Firestore impossible ($error)');
    }

    // 2. Contenu local
    final local = await _loadLocal(moduleId);

    if (local != null) return local;

    // 3. Génération IA
    final generated = await ApiService.instance.generateLesson(
      // Le schéma du backend n'accepte que A1…C1.
      level: levelId == 'C2' ? 'C1' : levelId,
      unitId: unitId,
      moduleId: moduleId,
      moduleType: 'vocabulary',
      topic: title,
    );

    final lesson = VocabularyLesson.tryParse(generated);

    if (lesson == null) {
      throw ApiException('La leçon générée est invalide. Réessaie.');
    }

    try {
      await moduleRef.update({'content': generated});
    } catch (error) {
      // Le cache est facultatif : la leçon reste utilisable.
      debugPrint('VOCABULAIRE : mise en cache impossible ($error)');
    }

    return lesson;
  }

  /// true si le module a déjà été terminé (évite de redonner de l'XP à chaque répétition).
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
