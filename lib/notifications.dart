import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Shows system notifications on the phone (works while the app process is alive).
class Notifier {
  static final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static int _id = 0;

  static Future<void> init() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _p.initialize(settings: const InitializationSettings(android: android));
      await _p
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static Future<void> show(String title, String body) async {
    if (!_ready) return;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'hazard_alerts',
          'Hazard alerts',
          channelDescription: 'Nearby road hazard alerts',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _p.show(
          id: _id++, title: title, body: body, notificationDetails: details);
    } catch (_) {}
  }
}
