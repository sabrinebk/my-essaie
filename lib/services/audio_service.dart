import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../core/constants.dart';
import 'api_service.dart';

/// Micro, haut-parleur et cache audio. Fonctionne sur Android, iOS, bureau ET Web
/// (path_provider n'existe pas sur le Web : on ne l'appelle jamais dans ce cas).
class AudioService {
  AudioService._();
  static final instance = AudioService._();

  final _recorder = AudioRecorder();
  final _player = AudioPlayer();
  final _tts = FlutterTts();

  // ───────────── Microphone (moteur « serveur Whisper ») ─────────────

  Future<bool> ensureMicPermission() => _recorder.hasPermission();

  Future<Directory> _tempDir() async {
    try {
      return await getTemporaryDirectory();
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  Future<void> startRecording() async {
    if (!await ensureMicPermission()) {
      throw Exception('Permission du microphone refusée.');
    }
    if (kIsWeb) {
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.wav), path: '');
      return;
    }
    final dir = await _tempDir();
    final path = '${dir.path}/shadowing_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 16000, numChannels: 1),
      path: path,
    );
  }

  /// Arrête l'enregistrement et retourne les octets (Web : blob, mobile/bureau : fichier).
  Future<Uint8List?> stopRecording() async {
    final path = await _recorder.stop();
    if (path == null) return null;
    if (kIsWeb) return http.readBytes(Uri.parse(path));
    return File(path).readAsBytes();
  }

  Future<void> cancelRecording() async {
    try {
      if (await _recorder.isRecording()) await _recorder.stop();
    } catch (_) {}
  }

  // ───────────── Haut-parleur ─────────────

  /// Voix de l'appareil (gratuit, hors-ligne). `slow` = lecture lente.
  Future<void> speakLocal(String text, {bool slow = false}) async {
    if (text.trim().isEmpty) return;

    // Le moteur SpeechSynthesis du navigateur peut refuser une lecture
    // automatique (voix indisponible, lecture non autorisée, etc.).
    // Une erreur audio ne doit jamais interrompre l'écran d'apprentissage.
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.setSpeechRate(
        slow ? (kIsWeb ? 0.6 : 0.3) : (kIsWeb ? 0.95 : 0.5),
      );
      await _tts.speak(text);
    } catch (_) {
      // La lecture reste facultative : l'apprenant peut continuer sans audio.
    }
  }

  /// Voix Azure (via le backend) avec cache local ; sans backend ou sur le Web : voix de l'appareil.
  Future<void> speakCached(String text, {bool slow = false}) async {
    if (kIsWeb || !kApiConfigured || slow) return speakLocal(text, slow: slow);
    try {
      final file = await _cacheFile(text);
      if (!await file.exists()) {
        await file.writeAsBytes(await ApiService.instance.tts(text));
      }
      await _player.play(DeviceFileSource(file.path));
    } catch (_) {
      await speakLocal(text);
    }
  }

  Future<File> _cacheFile(String text) async {
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final dir = Directory('${base.path}/audio_cache');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${text.hashCode.toUnsigned(32)}.mp3');
  }

  Future<int> cacheSizeBytes() async {
    if (kIsWeb) return 0;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/audio_cache');
      if (!await dir.exists()) return 0;
      var total = 0;
      await for (final f in dir.list()) {
        if (f is File) total += await f.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearCache() async {
    if (kIsWeb) return;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/audio_cache');
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> stopPlayback() async {
    try {
      await _player.stop();
      await _tts.stop();
    } catch (_) {}
  }
}
