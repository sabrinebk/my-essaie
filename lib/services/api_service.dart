import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../core/constants.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

/// Client FastAPI : token Firebase, vérification réseau et polling des jobs IA.
class ApiService {
  ApiService._();

  static final instance = ApiService._();
  static const _timeout = Duration(seconds: 30);
  static const _lessonPollInterval = Duration(seconds: 2);
  static const _lessonMaxWait = Duration(seconds: 90);
  static const _exerciseMaxWait = Duration(seconds: 25);

  Future<Map<String, String>> _headers({bool json = true}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> _ensureOnline() async {
    final result = await Connectivity().checkConnectivity();
    if (result.contains(ConnectivityResult.none)) {
      throw ApiException('Pas de connexion (Wi-Fi / 4G). Réessaie plus tard.');
    }
  }

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    if (response.statusCode >= 400) {
      var detail = '';
      try {
        final body = jsonDecode(utf8.decode(response.bodyBytes));
        if (body is Map && body['detail'] != null) {
          detail = ' : ${body['detail']}';
        }
      } catch (_) {}
      throw ApiException('Erreur serveur (${response.statusCode})$detail');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map) {
      throw ApiException('Réponse serveur invalide.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// Demande au backend de préparer tous les modules d'une unité en avance.
  /// Cette requête retourne immédiatement : la génération continue côté serveur.
  Future<Map<String, dynamic>> prefetchUnit({
    required String level,
    required String unitId,
  }) async {
    await _ensureOnline();
    final response = await http
        .post(
          Uri.parse('$kApiBaseUrl/generate-lesson/prefetch-unit'),
          headers: await _headers(),
          body: jsonEncode({'level': level, 'unit_id': unitId}),
        )
        .timeout(_timeout);
    return _decode(response);
  }

  /// Charge une leçon commune à tous les étudiants.
  /// Le backend renvoie le cache immédiatement ou un job, que cette méthode suit.
  Future<Map<String, dynamic>> generateLesson({
    required String level,
    required String unitId,
    required String moduleId,
    required String moduleType,
    required String topic,
  }) async {
    await _ensureOnline();

    final response = await http
        .post(
          Uri.parse('$kApiBaseUrl/generate-lesson'),
          headers: await _headers(),
          body: jsonEncode({
            'level': level,
            'unit_id': unitId,
            'module_id': moduleId,
            'type': moduleType,
            'topic': topic,
          }),
        )
        .timeout(_timeout);

    final initial = await _decode(response);
    if (initial['status'] == 'ready' && initial['content'] is Map) {
      return Map<String, dynamic>.from(initial['content'] as Map);
    }

    // Compatibilité temporaire avec un ancien backend qui renverrait le contenu direct.
    if (!initial.containsKey('status')) return initial;

    if (initial['status'] == 'failed') {
      throw ApiException(
        (initial['error'] ?? 'La génération de la leçon a échoué.').toString(),
      );
    }

    final stopwatch = Stopwatch()..start();
    final statusUri = Uri.parse(
      '$kApiBaseUrl/generate-lesson/'
      '${Uri.encodeComponent(level)}/'
      '${Uri.encodeComponent(unitId)}/'
      '${Uri.encodeComponent(moduleId)}/status',
    );

    while (stopwatch.elapsed < _lessonMaxWait) {
      await Future.delayed(_lessonPollInterval);
      final statusResponse = await http
          .get(statusUri, headers: await _headers())
          .timeout(_timeout);
      final status = await _decode(statusResponse);

      if (status['status'] == 'ready' && status['content'] is Map) {
        return Map<String, dynamic>.from(status['content'] as Map);
      }
      if (status['status'] == 'failed') {
        throw ApiException(
          (status['error'] ?? 'La génération de la leçon a échoué.').toString(),
        );
      }
    }

    throw ApiException(
      'La leçon est toujours en préparation. Tu peux revenir dans cette unité '
      'un peu plus tard : la génération continue sur le serveur.',
    );
  }

  /// Crée ou récupère des exercices privés adaptés aux résultats de cet étudiant.
  /// Les exercices ne sont jamais écrits dans le document de leçon partagé.
  Future<Map<String, dynamic>?> generatePersonalizedExercises({
    required String level,
    required String unitId,
    required String moduleId,
    required String moduleType,
    required String topic,
    required Map<String, dynamic> lesson,
  }) async {
    await _ensureOnline();

    final response = await http
        .post(
          Uri.parse('$kApiBaseUrl/generate-lesson/personalized-exercises'),
          headers: await _headers(),
          body: jsonEncode({
            'level': level,
            'unit_id': unitId,
            'module_id': moduleId,
            'type': moduleType,
            'topic': topic,
            'lesson': lesson,
          }),
        )
        .timeout(_timeout);

    final initial = await _decode(response);
    if (initial['status'] == 'ready' && initial['data'] is Map) {
      return Map<String, dynamic>.from(initial['data'] as Map);
    }

    final jobId = initial['job_id']?.toString();
    if (jobId == null || jobId.isEmpty || initial['status'] == 'failed') {
      return null;
    }

    final stopwatch = Stopwatch()..start();
    final statusUri = Uri.parse(
      '$kApiBaseUrl/generate-lesson/personalized-exercises/'
      '${Uri.encodeComponent(jobId)}',
    );

    while (stopwatch.elapsed < _exerciseMaxWait) {
      await Future.delayed(_lessonPollInterval);
      final statusResponse = await http
          .get(statusUri, headers: await _headers())
          .timeout(_timeout);
      final status = await _decode(statusResponse);

      if (status['status'] == 'ready' && status['data'] is Map) {
        return Map<String, dynamic>.from(status['data'] as Map);
      }
      if (status['status'] == 'failed') return null;
    }

    // Le jeu commun de la leçon reste disponible comme solution de repli.
    return null;
  }

  /// Explication IA d'une réponse d'exercice.
  Future<Map<String, dynamic>> exerciseFeedback({
    required String level,
    required String exerciseType,
    required String question,
    required String userAnswer,
    required String correctAnswer,
    String? topic,
  }) async {
    await _ensureOnline();
    final response = await http
        .post(
          Uri.parse('$kApiBaseUrl/feedback/exercise'),
          headers: await _headers(),
          body: jsonEncode({
            'level': level,
            'exercise_type': exerciseType,
            'question': question,
            'user_answer': userAnswer,
            'correct_answer': correctAnswer,
            'topic': topic,
            'language': 'fr',
          }),
        )
        .timeout(_timeout);
    return _decode(response);
  }

  /// Envoie l'enregistrement au backend : Whisper le transcrit.
  Future<Map<String, dynamic>> shadowing({
    required List<int> bytes,
    required String referenceText,
  }) async {
    await _ensureOnline();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$kApiBaseUrl/audio/shadowing'),
    )
      ..headers.addAll(await _headers(json: false))
      ..fields['reference_text'] = referenceText
      ..files.add(
        http.MultipartFile.fromBytes(
          'audio',
          bytes,
          filename: kIsWeb ? 'recording.wav' : 'recording.m4a',
        ),
      );

    final streamed = await request.send().timeout(_timeout);
    return _decode(await http.Response.fromStream(streamed));
  }

  /// TTS Azure (MP3). Retourne les octets ; AudioService gère le cache audio.
  Future<List<int>> tts(String text) async {
    await _ensureOnline();
    final response = await http
        .post(
          Uri.parse('$kApiBaseUrl/audio/tts'),
          headers: await _headers(),
          body: jsonEncode({'text': text}),
        )
        .timeout(_timeout);
    if (response.statusCode >= 400) {
      throw ApiException('TTS indisponible');
    }
    return response.bodyBytes;
  }

  /// Records a module attempt through the authenticated backend.
  /// The server validates access, applies the pass threshold and persists history.
  Future<Map<String, dynamic>> recordModuleAttempt({
    required String level,
    required String unitId,
    required String moduleId,
    required int score,
    required int total,
    required Duration duration,
    String? moduleType,
  }) async {
    await _ensureOnline();
    final now = DateTime.now();
    final localDate = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final response = await http.post(
      Uri.parse('$kApiBaseUrl/progress/module-attempt'),
      headers: await _headers(),
      body: jsonEncode({
        'level': level.toUpperCase(),
        'unit_id': unitId,
        'module_id': moduleId,
        if (moduleType != null) 'module_type': moduleType,
        'score': score,
        'total': total,
        'duration_seconds': duration.inSeconds,
        'local_date': localDate,
      }),
    ).timeout(_timeout);
    return _decode(response);
  }

  /// Records every final-level-quiz attempt; the server alone grants the unlock.
  Future<Map<String, dynamic>> recordLevelQuiz({
    required String level,
    required int score,
    required int total,
    required Duration duration,
  }) async {
    await _ensureOnline();
    final now = DateTime.now();
    final localDate = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final response = await http.post(
      Uri.parse('$kApiBaseUrl/progress/level-quiz'),
      headers: await _headers(),
      body: jsonEncode({
        'level': level.toUpperCase(),
        'score': score,
        'total': total,
        'duration_seconds': duration.inSeconds,
        'local_date': localDate,
      }),
    ).timeout(_timeout);
    return _decode(response);
  }


  /// Persists the placement assessment and chosen starting level server-side.
  Future<Map<String, dynamic>> recordPlacement({
    required List<Map<String, dynamic>> answers,
  }) async {
    await _ensureOnline();
    final response = await http.post(
      Uri.parse('$kApiBaseUrl/progress/placement'),
      headers: await _headers(),
      body: jsonEncode({'answers': answers}),
    ).timeout(_timeout);
    return _decode(response);
  }


  /// Records study duration in the learner's daily server-side aggregate.
  Future<void> recordStudyTime(Duration duration) async {
    if (duration.inSeconds <= 0) return;
    await _ensureOnline();
    final now = DateTime.now();
    final localDate = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final response = await http.post(
      Uri.parse('$kApiBaseUrl/progress/study-time'),
      headers: await _headers(),
      body: jsonEncode({
        'duration_seconds': duration.inSeconds,
        'local_date': localDate,
      }),
    ).timeout(_timeout);
    await _decode(response);
  }

}
