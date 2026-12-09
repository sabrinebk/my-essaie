import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// URL du backend FastAPI. Priorité à --dart-define=API_URL=...
/// Sinon : émulateur Android -> 10.0.2.2 ; bureau/iOS simulateur/web -> localhost.
/// (Téléphone réel : passer l'IP du PC avec --dart-define=API_URL=http://192.168.x.x:8000)
String get kApiBaseUrl {
  const fromEnv = String.fromEnvironment('API_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8000';
  return 'http://localhost:8000';
}

const List<String> kLevels = ['A1', 'A2', 'B1', 'B2', 'C1'];
const int kXpPerCorrect = 10;
const int kDailyGoalMinutes = 20;

/// true si un backend a été configuré (--dart-define=API_URL=...).
/// Sans backend : voix du téléphone/navigateur (TTS) + reconnaissance vocale de l'appareil.
bool get kApiConfigured => const String.fromEnvironment('API_URL').isNotEmpty;

/// Version affichée dans Profil (garder synchronisée avec pubspec.yaml).
const String kAppVersion = '1.0.0';
