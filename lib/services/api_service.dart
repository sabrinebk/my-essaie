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

/// Client du backend FastAPI : ajoute le token Firebase, gère hors-ligne et timeouts.
class ApiService {
  ApiService._();
  static final instance = ApiService._();
  static const _timeout = Duration(seconds: 30);

  Future<Map<String, String>> _headers({bool json = true}) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> _ensureOnline() async {
    final r = await Connectivity().checkConnectivity();
    if (r.contains(ConnectivityResult.none)) {
      throw ApiException('Pas de connexion (Wi-Fi / 4G). Réessaie plus tard.');
    }
  }

  Future<Map<String, dynamic>> _decode(http.Response res) async {
    if (res.statusCode >= 400) {
      throw ApiException('Erreur serveur (${res.statusCode})');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  /// Explication IA (LLM + RAG) d'une réponse d'exercice.
  Future<Map<String, dynamic>> exerciseFeedback({
    required String level,
    required String exerciseType,
    required String question,
    required String userAnswer,
    required String correctAnswer,
    String? topic,
  }) async {
    await _ensureOnline();
    final res = await http
        .post(Uri.parse('$kApiBaseUrl/feedback/exercise'),
            headers: await _headers(),
            body: jsonEncode({
              'level': level,
              'exercise_type': exerciseType,
              'question': question,
              'user_answer': userAnswer,
              'correct_answer': correctAnswer,
              'topic': topic,
              'language': 'fr',
            }))
        .timeout(_timeout);
    return _decode(res);
  }

  /// Envoie l'enregistrement (octets) au backend : Whisper le transcrit.
  /// Retourne au minimum {"transcript": "..."} ; l'app évalue ensuite mot par mot.
  Future<Map<String, dynamic>> shadowing({
    required List<int> bytes,
    required String referenceText,
  }) async {
    await _ensureOnline();
    final req = http.MultipartRequest('POST', Uri.parse('$kApiBaseUrl/audio/shadowing'))
      ..headers.addAll(await _headers(json: false))
      ..fields['reference_text'] = referenceText
      ..files.add(http.MultipartFile.fromBytes('audio', bytes,
          filename: kIsWeb ? 'recording.wav' : 'recording.m4a'));
    final streamed = await req.send().timeout(_timeout);
    return _decode(await http.Response.fromStream(streamed));
  }

  /// TTS Azure (MP3). Retourne les octets ; l'AudioService les met en cache.
  Future<List<int>> tts(String text) async {
    await _ensureOnline();
    final res = await http
        .post(Uri.parse('$kApiBaseUrl/audio/tts'),
            headers: await _headers(), body: jsonEncode({'text': text}))
        .timeout(_timeout);
    if (res.statusCode >= 400) throw ApiException('TTS indisponible');
    return res.bodyBytes;
  }
}
