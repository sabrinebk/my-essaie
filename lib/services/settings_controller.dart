import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firestore_service.dart';
import 'notification_service.dart';

/// Préférences de l'utilisateur (thème, son, rappel quotidien).
///
/// Stockées dans Firestore : users/{uid}.settings
/// {themeMode: light|dark, soundEnabled, remindersEnabled, reminderHour, reminderMinute}
class SettingsController extends ChangeNotifier {
  SettingsController._();

  static final instance = SettingsController._();

  ThemeMode _themeMode = ThemeMode.light;
  bool _soundEnabled = true;
  bool _remindersEnabled = false;
  int _reminderHour = 19;
  int _reminderMinute = 0;
  String _localeCode = 'fr';

  static const supportedLocales = <Locale>[
    Locale('en'), Locale('fr'), Locale('de'), Locale('es'), Locale('it'),
    Locale('pt'), Locale('ru'), Locale('tr'), Locale('zh'), Locale('ja'), Locale('ar'),
  ];

  static const supportedLanguageCodes = <String>[
    'en', 'fr', 'de', 'es', 'it', 'pt', 'ru', 'tr', 'zh', 'ja', 'ar',
  ];

  static const String _themePreferenceKey = 'fluingua_theme_mode';
  static const String _localePreferenceKey = 'fluingua_locale';

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get remindersEnabled => _remindersEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;
  String get localeCode => _localeCode;

  String get reminderLabel {
    final h = _reminderHour % 12 == 0 ? 12 : _reminderHour % 12;
    final m = _reminderMinute.toString().padLeft(2, '0');
    final period = _reminderHour < 12 ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  /// Charge le dernier thème choisi avant d'afficher les écrans d'authentification.
  Future<void> loadLocal() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedMode = preferences.getString(_themePreferenceKey);
      final savedLocale = preferences.getString(_localePreferenceKey);
      if (savedLocale != null && supportedLanguageCodes.contains(savedLocale)) {
        _localeCode = savedLocale;
      }
      if (savedMode == 'dark' || savedMode == 'light') {
        _themeMode = savedMode == 'dark' ? ThemeMode.dark : ThemeMode.light;
        notifyListeners();
      } else if (savedLocale != null && supportedLanguageCodes.contains(savedLocale)) {
        notifyListeners();
      }
    } catch (error) {
      debugPrint('RÉGLAGES : lecture locale impossible ($error)');
    }
  }

  Future<void> _persistThemeLocally(ThemeMode mode) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        _themePreferenceKey,
        mode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (error) {
      debugPrint('THÈME : sauvegarde locale impossible ($error)');
    }
  }

  Future<void> _persistLocaleLocally(String code) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_localePreferenceKey, code);
    } catch (error) {
      debugPrint('LANGUE : sauvegarde locale impossible ($error)');
    }
  }

  /// Applique les réglages lus dans le profil Firestore (à la connexion).
  void applyFromProfile(Map<String, dynamic> settings) {
    final savedMode = settings['themeMode'];
    final mode = savedMode == 'dark'
        ? ThemeMode.dark
        : savedMode == 'light'
            ? ThemeMode.light
            : _themeMode;
    final sound = settings['soundEnabled'] != false;
    final reminders = settings['remindersEnabled'] == true;
    final hour = (settings['reminderHour'] as num?)?.toInt() ?? 19;
    final minute = (settings['reminderMinute'] as num?)?.toInt() ?? 0;
    final savedLocale = settings['locale']?.toString();
    final locale = supportedLanguageCodes.contains(savedLocale) ? savedLocale! : _localeCode;

    final changed = mode != _themeMode ||
        sound != _soundEnabled ||
        reminders != _remindersEnabled ||
        hour != _reminderHour ||
        minute != _reminderMinute ||
        locale != _localeCode;

    _themeMode = mode;
    if (savedMode == 'dark' || savedMode == 'light') {
      unawaited(_persistThemeLocally(mode));
    }
    _soundEnabled = sound;
    _remindersEnabled = reminders;
    _reminderHour = hour;
    _reminderMinute = minute;
    _localeCode = locale;

    // Évite « setState pendant build » quand l'appel vient d'un initState.
    if (changed) scheduleMicrotask(notifyListeners);
  }

  /// Remet les réglages par défaut (à la déconnexion).
  void reset() {
    applyFromProfile(const {});
  }

  Future<void> setLocale(String code) async {
    if (!supportedLanguageCodes.contains(code) || code == _localeCode) return;
    _localeCode = code;
    notifyListeners();
    await _persistLocaleLocally(code);
    await _save({'locale': code});
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _persistThemeLocally(mode);
    await _save({'themeMode': mode == ThemeMode.dark ? 'dark' : 'light'});
  }

  Future<void> setSoundEnabled(bool value) async {
    _soundEnabled = value;
    notifyListeners();
    await _save({'soundEnabled': value});
  }

  /// Active / désactive le rappel quotidien. Retourne false si la
  /// planification de la notification a échoué (le réglage est alors annulé).
  Future<bool> setRemindersEnabled(bool value) async {
    // Les notifications locales n'existent pas sur le web (Chrome) : on
    // enregistre seulement le réglage, sans appeler le plugin.
    if (!kIsWeb) {
      try {
        if (value) {
          await NotificationService.instance.init();
          await NotificationService.instance.scheduleDailyReminder(
            hour: _reminderHour,
            minute: _reminderMinute,
          );
        } else {
          await NotificationService.instance.cancelReminders();
        }
      } catch (error) {
        debugPrint('RAPPEL QUOTIDIEN : $error');
        // Une désactivation ne doit jamais être bloquée par une erreur.
        if (value) return false;
      }
    }

    _remindersEnabled = value;
    notifyListeners();
    await _save({'remindersEnabled': value});
    return true;
  }

  Future<bool> setReminderTime(int hour, int minute) async {
    _reminderHour = hour;
    _reminderMinute = minute;
    notifyListeners();

    var ok = true;

    if (_remindersEnabled && !kIsWeb) {
      try {
        await NotificationService.instance.init();
        await NotificationService.instance.scheduleDailyReminder(
          hour: hour,
          minute: minute,
        );
      } catch (error) {
        debugPrint('RAPPEL QUOTIDIEN : $error');
        ok = false;
      }
    }

    await _save({'reminderHour': hour, 'reminderMinute': minute});
    return ok;
  }

  Future<void> _save(Map<String, dynamic> values) async {
    try {
      await FirestoreService.instance.updateSettings(values);
    } catch (error) {
      debugPrint('RÉGLAGES : sauvegarde impossible ($error)');
    }
  }
}
