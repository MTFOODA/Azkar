import '../../prayer_tracking/domain/prayer_completion_state_machine.dart';

/// Prayer IDs remain unchanged so previously recorded completions stay valid.
abstract final class WorshipGoals {
  static const prayers = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
  };

  static Map<String, String> dailyReading(DateTime day) => {
    'morning_quran': 'ورد الصباح',
    'evening_quran': 'ورد المساء',
    if (day.weekday == DateTime.friday) 'kahf_quran': 'سورة الكهف',
  };

  static Iterable<String> forDay(DateTime day) sync* {
    for (final id in prayers.keys) {
      yield id;
      yield '${id}_tasbeeh';
      yield '${id}_quran';
    }
    yield* dailyReading(day).keys;
  }
}

/// Arabic documentation: حالة هدف عبادة يومي قابلة للحساب دون افتراضات دينية.
enum DailyGoalMark { completed, open, notApplicable }

/// Arabic documentation: يحسب النسبة ويستبعد الأهداف غير المنطبقة.
class DailyWorshipProgress {
  const DailyWorshipProgress(this.marks);

  final Map<String, DailyGoalMark> marks;

  factory DailyWorshipProgress.forDay(
    DateTime date,
    Map<String, Map<String, Object?>> records,
    Iterable<PrayerCompletionState> states,
  ) {
    final key = date.toIso8601String().substring(0, 10);
    final completed = <String>{
      for (final state in states)
        if (state.identity.dateKey == key &&
            state.status == PrayerCompletionStatus.completed)
          state.identity.prayer.id,
    };
    return DailyWorshipProgress({
      for (final id in WorshipGoals.forDay(date))
        id: records[id]?['not_applicable'] == true
            ? DailyGoalMark.notApplicable
            : (WorshipGoals.prayers.containsKey(id)
                  ? completed.contains(id)
                  : records[id]?['completed'] == true)
            ? DailyGoalMark.completed
            : DailyGoalMark.open,
    });
  }

  String get breakdown {
    String count(bool Function(String key) match) {
      final items = marks.entries.where(
        (e) => match(e.key) && e.value != DailyGoalMark.notApplicable,
      );
      return '${items.where((e) => e.value == DailyGoalMark.completed).length}/${items.length}';
    }

    return 'صلاة ${count(WorshipGoals.prayers.containsKey)} · تسبيح ${count((id) => id.endsWith('_tasbeeh'))} · قرآن ${count((id) => id.endsWith('_quran'))}';
  }

  int get applicableCount =>
      marks.values.where((mark) => mark != DailyGoalMark.notApplicable).length;
  int get completedCount =>
      marks.values.where((mark) => mark == DailyGoalMark.completed).length;
  int? get percent => applicableCount == 0
      ? null
      : (completedCount * 100 / applicableCount).round();
  bool get hasRecord => marks.values.any((mark) => mark != DailyGoalMark.open);
}
