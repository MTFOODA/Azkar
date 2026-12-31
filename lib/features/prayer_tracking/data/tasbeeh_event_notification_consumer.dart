import 'package:timezone/timezone.dart' as timezone;

import '../../notifications/data/local_notification_service.dart';
import '../../notifications/domain/local_notification.dart';
import '../../prayer_times/domain/prayer_time_models.dart';
import '../../reminders/data/local_reminder_preferences_store.dart';
import '../../reminders/domain/reminder_preferences.dart';
import '../../reminders/domain/reminder_schedule_engine.dart';
import '../domain/prayer_completion_state_machine.dart';

class TasbeehEventNotificationConsumer {
  TasbeehEventNotificationConsumer({
    required this.notifications,
    required this.preferencesStore,
    required this.currentUserIdProvider,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LocalNotificationService notifications;
  final ReminderPreferencesLocalStore preferencesStore;
  final String? Function() currentUserIdProvider;
  final DateTime Function() _clock;

  // Resume and the live completion stream can drain the same outbox at once.
  Future<void> _tail = Future.value();

  Future<void> handle(PrayerCompletionTasbeehEvent event) {
    final task = _tail.then((_) => _schedule(event));
    _tail = task.catchError((Object _) {});
    return task;
  }

  Future<void> _schedule(PrayerCompletionTasbeehEvent event) async {
    if (currentUserIdProvider()?.trim() != event.userId) {
      throw StateError('The active account cannot consume this Tasbeeh event.');
    }
    final preferences =
        (await preferencesStore.read(event.userId))?.preferences ??
        ReminderPreferences.defaults;
    if (!preferences.postPrayerTasbeehEnabled) return;

    final zone = PrayerTimeZones.location(event.timezoneId);
    final now = timezone.TZDateTime.from(_clock(), zone);
    final eventDate = event.localDate;
    if (now.year != eventDate.year ||
        now.month != eventDate.month ||
        now.day != eventDate.day) {
      return;
    }
    final intended = timezone.TZDateTime.from(
      event.occurredAt,
      zone,
    ).add(Duration(minutes: preferences.postPrayerDelayMinutes));
    // Importing older launcher completions must not replay a backlog of alerts.
    if (now.difference(intended) > const Duration(minutes: 10)) return;
    final candidate = intended.isAfter(now)
        ? intended
        : now.add(const Duration(minutes: 1));
    final scheduledAt = ReminderQuietHours.defer(candidate, preferences);
    if (scheduledAt == null) return;
    final day = eventDate.toIso8601String().substring(0, 10);
    final prefix = 'post-prayer-tasbeeh:v1:$day:';
    final due = scheduledAt.millisecondsSinceEpoch;
    final existing = await notifications.registeredSchedules(event.userId);
    for (final key in existing.keys.where((key) => key.startsWith(prefix))) {
      final suffix = key.substring(prefix.length);
      if (suffix == event.id || suffix.startsWith('${event.prayer.id}:')) {
        return;
      }
      // Different prayers imported together or deferred to the same quiet-hours
      // boundary need only one identical reminder.
      final previous = int.tryParse(suffix.split(':').last);
      if (previous != null &&
          (previous - due).abs() < Duration.millisecondsPerMinute) {
        return;
      }
    }
    await notifications.scheduleIfAbsent(
      LocalNotificationRequest(
        accountId: event.userId,
        stableKey: '$prefix${event.prayer.id}:$due',
        title: 'تسبيح ما بعد الصلاة',
        body: 'حان وقت أذكار ما بعد الصلاة.',
        scheduledAt: scheduledAt,
        hideContentOnLockScreen: preferences.hideNotificationContent,
      ),
    );
  }
}
