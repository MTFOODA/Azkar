import '../../notifications/data/notification_history_store.dart';
import '../../notifications/domain/local_notification.dart';
import '../../notifications/data/local_notification_service.dart';

import 'dart:async';

import '../../quran/data/quran_program_store.dart';
import '../../home/presentation/home_daily_worship_section.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/app_logger.dart';
import '../../tasbeeh/data/electronic_tasbeeh_store.dart';
import '../../worship/domain/daily_worship_progress.dart';
import '../../worship/data/daily_worship_store.dart';
import '../../prayer_tracking/domain/prayer_completion_state_machine.dart';
import '../../prayer_times/domain/prayer_time_models.dart';
import '../../reminders/domain/reminder_preferences.dart';
import '../../ramadan/domain/ramadan_calendar.dart';

/// تُحضّر بيانات الودجات من المخازن الحقيقية، حتى قبل زيارة الصفحة للمرة الأولى.
final widgetSnapshotRefreshProvider = Provider(
  (ref) => WidgetSnapshotRefresh(ref),
);

/// تعتمد كل عملية على هوية بدء القراءة. يرفض أندرويد لقطة الحساب السابق.
class WidgetSnapshotRefresh {
  WidgetSnapshotRefresh(this.ref);
  final Ref ref;

  // Finish publishing even if the user has already left the session page.
  Future<void> worshipChanged() async {
    if (!ref.mounted) return;
    ref.invalidate(worshipRefreshProvider);
    await refresh('worship');
  }

  /// نقرأ النسخ المسجلة فقط عند التشغيل، أو نحضّر النوع المطلوب عند الإضافة.
  Future<void> refresh([String? key]) async {
    final bridge = ref.read(nativeWidgetBridgeProvider);
    if (!bridge.isSupported) return;
    final owner = ref.read(localUserIdProvider);
    try {
      if (key == null) {
        await bridge.selectNamespace(owner);
        unawaited(QuranProgramStore().publishNextPortion());
      }
      final keys = key == null
          ? (await bridge.instances()).map((r) => r['key'] as String).toSet()
          : {key};
      if (!ref.mounted || ref.read(localUserIdProvider) != owner) {
        return;
      }
      if (key == null || key == 'worship' || key == 'tasbeeh') {
        final actions = await bridge.drainTasbeehActions();
        if (!ref.mounted || ref.read(localUserIdProvider) != owner) return;
        if (actions.any((a) => a['dhikrId'] != null || a['selected'] != null)) {
          await ElectronicTasbeehStore(owner: owner)
              .applyWidgetActions(actions);
          if (!ref.mounted || ref.read(localUserIdProvider) != owner) return;
          ref.invalidate(worshipRefreshProvider);
          await bridge.acknowledgeTasbeehActions([
            for (final action in actions)
              if ((action['dhikrId'] != null || action['selected'] != null) &&
                  action['id'] is String)
                action['id'] as String,
          ]);
          keys.addAll({'tasbeeh', 'worship'});
        }
        final pending = actions.where((a) => a['goal'] is String);
        if (pending.isNotEmpty) {
          final ids = <String>[];
          for (final action in pending) {
            if (!ref.mounted || ref.read(localUserIdProvider) != owner) return;
            try {
              if (await _applyGoal(owner, action)) {
                if (action['stableKey'] is String &&
                    action['notificationId'] is int) {
                  await NotificationHistoryStore.record(
                    owner,
                    NotificationActionEvent(
                      notificationId: action['notificationId'] as int,
                      accountFingerprint:
                          LocalNotificationService.accountFingerprint(owner),
                      stableKey: action['stableKey'] as String,
                      actionId: action['snoozed'] == true
                          ? 'snooze'
                          : 'mark_complete',
                      receivedAt: DateTime.fromMillisecondsSinceEpoch(
                        action['at'] as int,
                      ),
                      wasColdStart: false,
                    ),
                  );
                }
                ids.add(action['id'] as String);
              }
            } catch (e, stack) {
              AppLogger.warning('Widget goal remains queued', e, stack);
            }
          }
          if (ids.isNotEmpty) {
            await bridge.acknowledgeTasbeehActions(ids);
            if (!ref.mounted || ref.read(localUserIdProvider) != owner) return;
            ref.invalidate(worshipRefreshProvider);
          }
        }
        if (key == null) {
          keys.addAll({'tasbeeh', 'worship'});
        }
      }
      await Future.wait([for (final k in keys) _load(k, owner)]);
    } catch (e, stack) {
      AppLogger.warning('Widget initialization failed', e, stack);
    }
  }

  Future<bool> setPrayer(
    String owner,
    String id,
    DateTime day,
    bool completed,
  ) async {
    if (!WorshipGoals.prayers.containsKey(id) ||
        owner != ref.read(localUserIdProvider)) {
      return false;
    }
    final now = DateTime.now();
    final stamp =
        day.year == now.year && day.month == now.month && day.day == now.day
        ? now
        : DateTime(day.year, day.month, day.day, 12);
    final changed = await _applyGoal(owner, {
      'goal': id,
      'at': stamp.millisecondsSinceEpoch,
    }, completed: completed);
    if (changed && ref.mounted) {
      ref.invalidate(worshipRefreshProvider);
      await refresh('worship');
    }
    return changed;
  }

  Future<bool> _applyGoal(
    String owner,
    Map<String, Object?> action, {
    bool completed = true,
  }) async {
    if (action['stableKey'] is String &&
        LocalNotificationService.stableNotificationId(
              owner,
              action['stableKey'] as String,
            ) !=
            action['notificationId']) {
      return false;
    }
    final pressed = DateTime.fromMillisecondsSinceEpoch(action['at'] as int);
    final at = action['prayerTime'] is int
        ? DateTime.fromMillisecondsSinceEpoch(action['prayerTime'] as int)
        : pressed;
    final goal = action['goal'] as String;
    final store = DailyWorshipStore();
    if ((await store.readDay(at))[goal]?['not_applicable'] == true) return true;
    if (!ref.mounted || ref.read(localUserIdProvider) != owner) return false;
    if (!WorshipGoals.forDay(at).contains(goal)) return false;
    if (!WorshipGoals.prayers.containsKey(goal)) {
      await store.setCompleted(at, goal, true);
      return true;
    }
    final prayer = TrackedPrayerX.fromId(goal);
    if (prayer == null) return false;
    PrayerTimeZones.initialize();
    final machine = ref.read(prayerCompletionStateMachineProvider);
    final history = await ref
        .read(localPrayerCompletionStoreProvider)
        .occurrencesForAccount(userId: owner);
    final state = history
        .where(
          (s) =>
              s.identity.prayer == prayer &&
              (action['occurrence'] != null
                  ? s.identity.id == action['occurrence']
                  : s.identity.dateKey ==
                        at.toIso8601String().substring(0, 10)),
        )
        .firstOrNull;
    if (completed && state?.status == PrayerCompletionStatus.completed) {
      return true;
    }
    var prayerTime = state?.prayerTime;
    if (prayerTime == null &&
        action['prayerTime'] is int &&
        action['timezone'] is String) {
      prayerTime = PrayerTimeZones.localDateTime(
        DateTime.fromMillisecondsSinceEpoch(action['prayerTime'] as int),
        action['timezone'] as String,
      );
    }
    if (prayerTime == null) {
      final prefs =
          (await ref.read(reminderPreferencesLocalStoreProvider).read(owner))
              ?.preferences ??
          ReminderPreferences.defaults;
      final location = await ref
          .read(localPrayerScheduleLocationStoreProvider)
          .resolve(userId: owner, preferences: prefs);
      if (location == null) return false;
      final calendar = await ref
          .read(prayerTimesServiceProvider)
          .fetchCalendarForInstant(
            location: location,
            instant: at,
            calculationMethod: prefs.calculationMethod,
            asrMethod: prefs.asrMethod,
          );
      prayerTime = calendar.dayForInstant(at)?.timeFor(prayer.prayerTimeName);
    }
    if (prayerTime == null ||
        !ref.mounted ||
        ref.read(localUserIdProvider) != owner) {
      return false;
    }
    if (action['snoozed'] == true) {
      await machine.importScheduledRetry(
        userId: owner,
        prayer: prayer,
        prayerTime: prayerTime,
        pressedAt: pressed,
      );
      return true;
    }
    await machine.setManuallyCompleted(
      userId: owner,
      prayer: prayer,
      prayerTime: prayerTime,
      completed: completed,
      completedAt: pressed,
    );
    return true;
  }

  /// إخفاق قراءة نوع واحد لا يمنع ظهور بقية الودجات.
  Future<void> _load(String key, String owner) async {
    final bridge = ref.read(nativeWidgetBridgeProvider);
    final now = DateTime.now();
    try {
      switch (key) {
        case 'tasbeeh':
          final store = ElectronicTasbeehStore(owner: owner);
          final active = await store.activeDhikr();
          final selected =
              active[(await store.selectedIndex()).clamp(0, active.length - 1)];
          final counts = await store.snapshotCounts(now);
          await bridge.updateSnapshot(
            key: key,
            namespace: owner,
            title: 'المسبحة الإلكترونية',
            primary: selected.$2,
            secondary: 'مجموع اليوم ${counts.first.$2}',
            route: '/tasbeeh',
            dhikrId: selected.$1,
            details: {
              'date':
                  '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}',
              ...await store.sessionDetails(now),
              'total': counts.first.$2,
              'targets': await store.roundTargets(),
              'order': [for (final d in active) d.$1],
              'labels': {for (final d in active) d.$1: d.$2},
              for (var j = 0; j < counts.length && j < active.length; j++)
                active[j].$1: counts[j].$1,
            },
          );
        case 'worship':
          final states = await ref
              .read(localPrayerCompletionStoreProvider)
              .occurrencesForAccount(userId: owner);
          final goals = await DailyWorshipStore().readDay(now);
          final p = DailyWorshipProgress.forDay(now, goals, states);
          await bridge.updateSnapshot(
            key: key,
            namespace: owner,
            title: 'متابعة العبادة اليومية',
            primary: p.percent == null
                ? 'لا أهداف منطبقة'
                : '${p.completedCount} من ${p.applicableCount} أهداف · ${p.percent}٪',
            secondary: p.breakdown,
            route: '/worship',
            details: {
              'date': now
                  .toIso8601String()
                  .substring(0, 10)
                  .replaceAll('-', ''),
              'marks': p.marks.map((k, v) => MapEntry(k, v.name)),
            },
            progress: (p.percent ?? 0) / 100,
          );
        case 'ramadan':
          PrayerTimeZones.initialize();
          final service = ref.read(prayerTimesServiceProvider);
          final store = ref.read(localPrayerScheduleLocationStoreProvider);
          final prefs =
              (await ref
                      .read(reminderPreferencesLocalStoreProvider)
                      .read(owner))
                  ?.preferences ??
              ReminderPreferences.defaults;
          final location = await store.resolve(
            userId: owner,
            preferences: prefs,
          );
          if (location == null) {
            await bridge.updateSnapshot(
              key: key,
              namespace: owner,
              title: 'رمضان والإمساكية',
              primary: 'حدّد موقع الصلاة لعرض الإمساكية',
              secondary: '',
              route: '/worship/ramadan',
            );
            return;
          }
          final current = await service.fetchCalendarForInstant(
            location: location,
            instant: now,
            calculationMethod: prefs.calculationMethod,
            asrMethod: prefs.asrMethod,
          );
          final days = await loadRamadanDays(
            current.dayForInstant(now)!,
            current,
            (y, m) => service.fetchMonthlyCalendar(
              location: location,
              month: PrayerMonth(y, m),
              calculationMethod: prefs.calculationMethod,
              asrMethod: prefs.asrMethod,
            ),
          );
          if (days.isEmpty) return;
          await bridge.updateSnapshot(
            key: key,
            namespace: owner,
            title: 'رمضان والإمساكية',
            primary: 'الإمساكية المحسوبة',
            secondary: '',
            route: '/worship/ramadan',
            details: {
              'timezone': current.timezoneId,
              'days': [
                for (final d in days)
                  [
                    d.hijri!.day,
                    d.timeFor(PrayerName.fajr).millisecondsSinceEpoch,
                    d.timeFor(PrayerName.maghrib).millisecondsSinceEpoch,
                  ],
              ],
            },
          );
      }
    } catch (e, stack) {
      AppLogger.warning('Widget refresh failed for $key', e, stack);
    }
  }
}
