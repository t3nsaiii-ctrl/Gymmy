import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Phone notifications: "rest over" (so you hear about it while in another app),
/// morning weigh-in reminders and progress-photo check-in reminders.
/// Scheduled with the system at the moment rest ends, so it fires even if the
/// app is paused in the background.
class RestNotifier {
  RestNotifier._();
  static final instance = RestNotifier._();

  static const _id = 1001;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _asked = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/launcher_icon'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  /// Ask for notification permission once (Android 13+ and iOS show a prompt).
  Future<void> ensurePermission() async {
    if (!_ready || _asked) return;
    _asked = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true);
    } catch (_) {}
  }

  Future<void> scheduleRestOver(DateTime when) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id);
      if (!when.isAfter(DateTime.now())) return;
      await _plugin.zonedSchedule(
        id: _id,
        title: 'Rest over 💪',
        body: 'Time for your next set.',
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'rest_timer',
            'Rest timer',
            channelDescription: 'Tells you when your rest between sets is over',
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            enableVibration: true,
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule rest notification: $e');
    }
  }

  static const _remindersChannel = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Morning weigh-in and progress photo reminders',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> _scheduleAt(
    int id,
    DateTime when,
    String title,
    String body,
  ) async {
    if (!_ready || !when.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(when, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: _remindersChannel,
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule reminder: $e');
    }
  }

  /// Morning weigh-in reminders for the next 7 days at [minutes] past midnight.
  /// Today is skipped if already logged (or the time has passed). Re-run whenever
  /// a weight is logged, the setting changes or the app opens, so the week rolls forward.
  Future<void> syncWeighIns({
    required bool enabled,
    required int minutes,
    required bool loggedToday,
  }) async {
    if (!_ready) return;
    for (var i = 0; i < 7; i++) {
      try {
        await _plugin.cancel(id: 2000 + i);
      } catch (_) {}
    }
    if (!enabled) return;
    final now = DateTime.now();
    var slot = 0;
    for (var d = 0; d < 8 && slot < 7; d++) {
      final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
      final when = day.add(Duration(minutes: minutes));
      if (d == 0 && (loggedToday || !when.isAfter(now))) continue;
      await _scheduleAt(
        2000 + slot,
        when,
        'Morning weigh-in ⚖️',
        'Weigh yourself before eating or drinking, then log it in Gymmy.',
      );
      slot++;
    }
  }

  static const _photoId = 3001;

  Future<void> schedulePhotoReminder(DateTime when, String label) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _photoId);
    } catch (_) {}
    await _scheduleAt(
      _photoId,
      when,
      'Progress photo check-in 📸',
      '$label starts today. Take your front, side and back photos before training.',
    );
  }

  Future<void> cancelPhotoReminder() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _photoId);
    } catch (_) {}
  }

  Future<void> cancel() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }
}
