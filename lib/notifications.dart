// Draw-night reminders — LOCAL notifications only (no Firebase, no
// server, no APNs key). One reminder 1 hour before each upcoming draw
// for the next 14 days. Real push via Firebase comes after launch.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'draw_schedule.dart';

class NotificationService {
  static const _prefKey = 'draw_reminders_enabled';
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? false;
  }

  static Future<void> init() async {
    if (kIsWeb || _initialized) return;
    tzdata.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  /// Schedules (or cancels) draw reminders according to [enabled].
  /// Persists the choice so it survives restarts.
  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    if (enabled) {
      await _requestPermission();
      await scheduleDrawReminders();
    } else {
      await _plugin.cancelAll();
    }
  }

  static Future<void> _requestPermission() async {
    if (kIsWeb) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    await ios?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// (Re)schedules reminders for every draw in the next 14 days.
  /// Call on app start when reminders are enabled.
  static Future<void> scheduleDrawReminders() async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancelAll();
    final draws = upcomingDraws(days: 14);
    var id = 0;
    for (final draw in draws) {
      id++;
      final reminderUtc =
          draw.instantUtc.subtract(const Duration(hours: 1));
      if (reminderUtc.isBefore(DateTime.now().toUtc())) continue;
      final gameName =
          draw.gameKey == 'POWERBALL' ? 'Powerball' : 'Mega Millions';
      await _plugin.zonedSchedule(
        id: id,
        title: '$gameName draw tonight',
        body: '$gameName draws tonight at ${drawTimeLabel(draw.gameKey)} — '
            'check your numbers after the draw.',
        scheduledDate: tz.TZDateTime.from(reminderUtc, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'draw_reminders',
            'Draw reminders',
            channelDescription: 'Reminders on lottery draw nights',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  /// Re-schedules if the user previously enabled reminders.
  static Future<void> rescheduleIfEnabled() async {
    if (await isEnabled()) {
      await scheduleDrawReminders();
    }
  }
}
