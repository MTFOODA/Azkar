import 'dart:convert';

import 'package:azkar/features/notifications/data/prayer_background_action.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const native = MethodChannel('azkar/home_widget');
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final records = <Map>[];
  final calls = <MethodCall>[];
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    records.clear();
    calls.clear();
    messenger.setMockMethodCallHandler(native, (c) async {
      if (c.method != 'recordPrayerResponse') return null;
      final event = jsonDecode(c.arguments as String) as Map;
      if (event['owner'] != 'active') return null;
      records.add(event);
      return 7;
    });
    messenger.setMockMethodCallHandler(plugin, (c) async {
      calls.add(c);
      if (c.method == 'canScheduleExactNotifications') return true;
      return null;
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(native, null);
    messenger.setMockMethodCallHandler(plugin, null);
  });
  Future<void> respond(String action, {String user = 'active', int id = 10}) =>
      handlePrayerInBackground(
        NotificationResponse(
          id: id,
          actionId: action,
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          payload: jsonEncode({
            'version': 1,
            'account': user,
            'key': 'prayer-completion:v1:sample:reminder:1',
            'occurrence': 'sample',
            'sourceId': id,
            'firstId': 10,
            'retryId': 11,
            'wirdId': 12,
            'goal': 'fajr',
            'timezone': 'Africa/Cairo',
            'retryKey': 'prayer-completion:v1:sample:reminder:2',
            'wirdKey': 'quran-prayer:v1:fajr:sample',
            'prayerTime': DateTime.now().millisecondsSinceEpoch,
          }),
        ),
      );
  test('prayed posts a seven-verse wird without a foreground action', () async {
    await respond('mark_complete');
    expect(records.single['snoozed'], false);
    final shown = calls.singleWhere((c) => c.method == 'show').arguments as Map;
    expect(shown['id'], 12);
    expect(shown['body'], contains('7'));
    expect(
      jsonDecode(shown['payload'] as String)['key'],
      'quran-prayer:v1:fajr:sample',
    );
    expect(calls.where((c) => c.method == 'zonedSchedule'), isEmpty);
  });
  test('one retry has only the background prayed button and cannot be snoozed again', () async {
    await respond('snooze');
    await respond('snooze', id: 11);
    expect(records.single['snoozed'], true);
    final scheduled =
        calls.singleWhere((c) => c.method == 'zonedSchedule').arguments as Map;
    expect(scheduled['id'], 11);
    final buttons = scheduled['platformSpecifics']['actions'] as List;
    expect(buttons.single['id'], 'mark_complete');
    expect(buttons.single['showsUserInterface'], false);
    expect(jsonDecode(scheduled['payload'] as String)['sourceId'], 11);
  });
  test('another account cannot schedule a response', () async {
    await respond('mark_complete', user: 'other');
    expect(records, isEmpty);
    expect(calls, isEmpty);
  });
}
