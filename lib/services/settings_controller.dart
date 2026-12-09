import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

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

  ThemeMode get themeMode => _themeMode;
  bool get soundEnabled => _soundEnabled;
  bool get remindersEnabled => _remindersEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;

  String get reminderLabel {
    final h = _reminderHour % 12 == 0 ? 12 : _reminderHour % 12;
    final m = _reminderMinute.toString().padLeft(2, '0');
    final period = _reminderHour < 12 ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  /// Applique les réglages lus dans le profil Firestore (à la connexion).
  void applyFromProfile(Map<String, dynamic> settings) {
    final mode = settings['themeMode'] == 'dark' ? ThemeMode.dark : ThemeMode.light;
    final sound = settings['soundEnabled'] != false;
    final reminders = settings['remindersEnabled'] == true;
    final hour = (settings['reminderHour'] as num?)?.toInt() ?? 19;
    final minute = (settings['reminderMinute'] as num?)?.toInt() ?? 0;

    final changed = mode != _themeMode ||
        sound != _soundEnabled ||
        reminders != _remindersEnabled ||
        hour != _reminderHour ||
        minute != _reminderMinute;

    _themeMode = mode;
    _soundEnabled = sound;
    _remindersEnabled = reminders;
    _reminderHour = hour;
    _reminderMinute = minute;

    // Évite « setState pendant build » quand l'appel vient d'un initState.
    if (changed) scheduleMicrotask(notifyListeners);
  }

  /// Remet les réglages par défaut (à la déconnexion).
  void reset() {
    applyFromProfile(const {});
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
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
