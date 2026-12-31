import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/utils/app_logger.dart';
import '../../prayer_times/domain/prayer_time_models.dart';

/// This engine has no foreground activity or Sembast connection. Persist the
/// response in the same account-scoped inbox as a launcher tap.
@pragma('vm:entry-point')
Future<void> handlePrayerInBackground(NotificationResponse response) async {
  try {
    final at = DateTime.now();
    final action = response.actionId;
    if (response.payload == null ||
        (action != 'snooze' && action != 'mark_complete')) {
      return;
    }
    final data = jsonDecode(response.payload!) as Map<String, dynamic>;
    if (data['version'] != 1 ||
        data['sourceId'] != response.id ||
        data['occurrence'] == null) {
      return;
    }
    final snooze = action == 'snooze';
    if (snooze && response.id == data['retryId']) return;
    final count = await const MethodChannel('azkar/home_widget')
        .invokeMethod<int>(
          'recordPrayerResponse',
          jsonEncode({
            'owner': data['account'],
            'stableKey': data['key'],
            'notificationId': response.id,
            'at': at.millisecondsSinceEpoch,
            'id': '${data["occurrence"]}:$action',
            'occurrence': data['occurrence'],
            'goal': data['goal'],
            'snoozed': snooze,
            if (data['prayerTime'] != null) 'prayerTime': data['prayerTime'],
            'timezone': data['timezone'],
          }),
        );
    if (count == null) return;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.cancel(id: data['firstId'] as int);
    const names = {
      'fajr': 'الفجر',
      'dhuhr': 'الظهر',
      'asr': 'العصر',
      'maghrib': 'المغرب',
      'isha': 'العشاء',
    };
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'azkar_reminders',
        'تنبيهات ذكر و صدقة',
        icon: 'ic_notification',
        importance: Importance.high,
        priority: Priority.high,
        visibility: data['hide'] == true
            ? NotificationVisibility.private
            : NotificationVisibility.public,
        actions: snooze
            ? const [
                AndroidNotificationAction(
                  'mark_complete',
                  'صليت',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ]
            : const [],
      ),
    );
    if (snooze) {
      PrayerTimeZones.initialize();
      final exact = await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.canScheduleExactNotifications();
      final when = tz.TZDateTime.from(
        at,
        PrayerTimeZones.location(data['timezone'] as String),
      ).add(const Duration(minutes: 10));
      await plugin.zonedSchedule(
        id: data['retryId'] as int,
        title: 'تذكير أخير بالصلاة',
        body: 'هل صليت ${names[data["goal"]]}؟',
        scheduledDate: when,
        notificationDetails: details,
        androidScheduleMode: exact == true
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: jsonEncode({
          ...data,
          'key': data['retryKey'],
          'sourceId': data['retryId'],
        }),
      );
      return;
    }
    await plugin.cancel(id: data['retryId'] as int);
    if (count == 0) return;
    await plugin.show(
      id: data['wirdId'] as int,
      title: 'حان وقت ورد الصلاة',
      body: 'وردك الآن $count آية · اضغط للقراءة من موضعك في المصحف',
      notificationDetails: details,
      payload: jsonEncode({
        'version': 1,
        'account': data['account'],
        'key': data['wirdKey'],
      }),
    );
  } on Object catch (error, trace) {
    AppLogger.warning('Background prayer action failed', error, trace);
  }
}
