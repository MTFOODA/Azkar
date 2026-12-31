import 'package:azkar/features/worship/domain/daily_worship_progress.dart';
import 'package:azkar/features/worship/data/daily_worship_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test(
    '17 daily targets and a distinct Friday reading, without automatic credit',
    () async {
      final db = await openNewInMemoryDatabase();
      addTearDown(db.close);
      final store = DailyWorshipStore(databaseProvider: () async => db);
      final thursday = DateTime(2026, 12, 31);
      final friday = DateTime(2027, 1, 1);
      expect(WorshipGoals.forDay(thursday).toSet(), hasLength(17));
      expect(WorshipGoals.forDay(friday).toSet(), hasLength(18));
      expect(WorshipGoals.forDay(thursday), isNot(contains('kahf_quran')));
      await store.setCompleted(friday, 'kahf_quran', true);
      await store.setCompleted(friday, 'asr_tasbeeh', true);
      await store.setCompleted(friday, 'asr_quran', true);
      await store.setCompleted(friday, 'asr_quran', true);
      final result = DailyWorshipProgress.forDay(
        friday,
        await store.readDay(friday),
        [],
      );
      expect(result.marks['asr'], DailyGoalMark.open);
      expect(result.completedCount, 3);
      expect(result.percent, 17);
      expect(result.breakdown, contains('2/8'));
      final previous = DailyWorshipProgress.forDay(
        thursday,
        await store.readDay(thursday),
        [],
      );
      expect(previous.completedCount, 0);
      expect(previous.applicableCount, 17);
      await store.setNotApplicable(friday, 'asr_tasbeeh', true);
      final restored = (await store.readAllDays())['2027-01-01']!;
      final adjusted = DailyWorshipProgress.forDay(friday, restored, []);
      expect(adjusted.completedCount, 2);
      expect(adjusted.applicableCount, 17);
    },
  );

  test('legacy seven equally weighted goals produce expected percentage', () {
    final progress = DailyWorshipProgress({
      'fajr': DailyGoalMark.completed,
      'dhuhr': DailyGoalMark.completed,
      'asr': DailyGoalMark.open,
      'maghrib': DailyGoalMark.open,
      'isha': DailyGoalMark.open,
      'morning_quran': DailyGoalMark.completed,
      'evening_quran': DailyGoalMark.open,
    });
    expect(progress.applicableCount, 7);
    expect(progress.completedCount, 3);
    expect(progress.percent, 43);
  });

  test(
    'not-applicable goals leave the denominator and empty denominator is N/A',
    () {
      final progress = DailyWorshipProgress({
        'fajr': DailyGoalMark.completed,
        'dhuhr': DailyGoalMark.notApplicable,
        'quran': DailyGoalMark.notApplicable,
      });
      expect(progress.applicableCount, 1);
      expect(progress.percent, 100);
      expect(
        DailyWorshipProgress({'fajr': DailyGoalMark.notApplicable}).percent,
        isNull,
      );
    },
  );

  test('unrecorded goals do not count as a recorded historical day', () {
    expect(
      DailyWorshipProgress({
        'fajr': DailyGoalMark.open,
        'quran': DailyGoalMark.open,
      }).hasRecord,
      isFalse,
    );
    expect(
      DailyWorshipProgress({'quran': DailyGoalMark.completed}).hasRecord,
      isTrue,
    );
  });

  test('Quran goals persist by local date and support undo and N/A', () async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    final store = DailyWorshipStore(databaseProvider: () async => database);
    final today = DateTime(2026, 12, 29);
    await store.setCompleted(today, 'morning_quran', true);
    await store.setNotApplicable(today, 'evening_quran', true);
    expect((await store.readDay(today))['morning_quran']?['completed'], isTrue);
    expect(
      (await store.readDay(today))['evening_quran']?['not_applicable'],
      isTrue,
    );
    await store.setCompleted(today, 'morning_quran', false);
    expect(
      (await store.readDay(today))['morning_quran']?['completed'],
      isFalse,
    );
    expect(
      (await store.readDay(
        today.add(const Duration(days: 1)),
      ))['morning_quran'],
      isEmpty,
    );
  });
}
