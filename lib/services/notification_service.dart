import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Service gérant les notifications locales (rappels quotidiens).
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  // ── INITIALISATION ──
  Future<void> init() async {
    tzdata.initializeTimeZones();
    
    // 👇 On retire 'const' car les paramètres iOS de la nouvelle version ne le permettent plus
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    
    await _plugin.initialize(settings);
    
    // Demande de permissions Android
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
        
    // Demande de permissions iOS
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  // ── PLANIFICATION D'UN RAPPEL QUOTIDIEN ──
  /// Programme un rappel chaque jour à `hour:minute` (heure locale du téléphone).
  Future<void> scheduleDailyReminder({int hour = 19, int minute = 0}) async {
    final now = DateTime.now();
    var when = DateTime(now.year, now.month, now.day, hour, minute);
    
    // Si l'heure est déjà passée aujourd'hui, on programme pour demain
    if (when.isBefore(now)) {
      when = when.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      1, // ID de la notification
      'FluIngUA',
      "C'est l'heure de ta leçon d'anglais ! Garde ta série.",
      tz.TZDateTime.from(when, tz.UTC),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder', 
          'Rappels quotidiens',
          importance: Importance.high, 
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // Répétition quotidienne
    );
  }

  // ── ANNULATION DES RAPPELS ──
  Future<void> cancelReminders() => _plugin.cancelAll();
}