import 'package:shared_preferences/shared_preferences.dart';

import '../domain/local_notification.dart';
import 'local_notification_service.dart';

/// Store interactions only. A scheduled alarm is not proof of delivery.
class NotificationHistoryStore {
  static String _key(String user) =>
      'notification.interactions.v1.${LocalNotificationService.accountFingerprint(user)}';
  static Future<void> _pending = Future.value();
  static Future<void> record(String user, NotificationActionEvent event) {
    if (event.accountFingerprint !=
        LocalNotificationService.accountFingerprint(user)) {
      return Future.value();
    }
    return _pending = _pending
        .then((_) async {
          final p = await SharedPreferences.getInstance();
          final key = _key(user);
          final kind = ['quran', 'prayer', 'tasbeeh', 'azkar', 'kahf']
              .firstWhere(
                event.stableKey.toLowerCase().contains,
                orElse: () => 'other',
              );
          final row = '${event.receivedAt.millisecondsSinceEpoch}|$kind';
          final rows = p.getStringList(key) ?? [];
          if (!rows.contains(row)) {
            await p.setStringList(key, [row, ...rows.take(249)]);
          }
        })
        .catchError((Object _) {
          /* History must never prevent opening the app. */
        });
  }

  static Future<Set<String>> reviewed(String user) async {
    final p = await SharedPreferences.getInstance();
    return (p.getStringList('${_key(user)}.reviewed') ?? <String>[]).toSet();
  }

  static Future<void> setReviewed(String user, Iterable<String> values) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('${_key(user)}.reviewed', values.take(250).toList());
  }

  static Future<List<(DateTime, String)>> read(String user) async {
    await _pending;
    final p = await SharedPreferences.getInstance();
    final items = <(DateTime, String)>[];
    for (final row in p.getStringList(_key(user)) ?? <String>[]) {
      final fields = row.split('|');
      final ms = int.tryParse(fields.first);
      if (fields.length == 2 && ms != null && ms.abs() < 8640000000000000) {
        items.add((DateTime.fromMillisecondsSinceEpoch(ms), fields.last));
      }
    }
    return items;
  }
}
