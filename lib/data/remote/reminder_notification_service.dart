import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

abstract class NotificationService {
  //bunu bildirim göndermek için kullanırsın
  Future<void> showPaymentReminder({
    required int id,
    required String title,
    required String body,
  });

  /// [when] anında gösterilecek bildirimi zamanlar (uygulama kapalıyken de çalışır).
  /// Geçmiş bir zaman verilirse sessizce atlanır.
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  });

  Future<void> cancelReminder(int id);
}

class FlutterLocalNotificationService implements NotificationService {
  static const _channelId = 'paytrack_reminders';
  static const _channelName = 'Payment Reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  FlutterLocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    _initialized = true;
  }

  @override
  Future<void> showPaymentReminder({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      await _ensureInitialized();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('Notification skipped: $e');
    }
  }

  @override
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    try {
      await _ensureInitialized();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      // Tek seferlik bildirim olduğu için an (instant) yeterli; UTC olarak
      // verildiği için cihaz saat dilimini ayrıca almaya gerek yok.
      final utc = when.toUtc();
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
          utc.second,
        ),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Reminder not scheduled: $e');
    }
  }

  @override
  Future<void> cancelReminder(int id) async {
    try {
      await _ensureInitialized();
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('Reminder not cancelled: $e');
    }
  }
}
