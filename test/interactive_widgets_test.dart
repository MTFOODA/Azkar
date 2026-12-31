import 'package:flutter/services.dart';
import 'package:azkar/features/worship/data/daily_worship_store.dart';
import 'package:azkar/features/tasbeeh/data/electronic_tasbeeh_store.dart';
import 'package:azkar/features/quran/data/quran_program_store.dart';
import 'package:azkar/features/home_widget/data/widget_layout_preferences.dart';
import 'package:azkar/core/storage/local_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('automatic session reads the actual launcher channel and releases a manual override at the next prayer', () async {
    const channel = MethodChannel('azkar/feature_widgets');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var window = 'dhuhr';
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'currentTasbeehPrayer');
      return window;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final db = await openNewInMemoryDatabase();
    addTearDown(db.close);
    final store = ElectronicTasbeehStore(databaseProvider: () async => db);
    final now = DateTime(2026, 12, 31, 12);
    expect((await store.sessionDetails(now))['prayer'], 'dhuhr');
    await store.choosePrayer(now, 'fajr', window);
    expect((await store.sessionDetails(now))['prayer'], 'fajr');
    window = 'asr';
    expect((await store.sessionDetails(now))['prayer'], 'asr');
  });

  test('optional library entries persist by ID without affecting the four core quotas', () async {
    final db = await openNewInMemoryDatabase();
    addTearDown(db.close);
    final counter = ElectronicTasbeehStore(databaseProvider: () async => db);
    final extra = optionalDhikr.last;
    await counter.setExtras({extra.$1, 'invalid user supplied text'});
    expect(await counter.activeDhikr(), [...electronicDhikr, extra]);
    expect((await counter.roundTargets())[extra.$1], 33);
    final day = DateTime(2026, 12, 31);
    await counter.increment(day, extra.$1, prayer: 'isha');
    expect((await counter.snapshotCounts(day)).last, (1, 1));
    expect((await counter.sessions(day))['isha']!.values, everyElement(0));
    await counter.setExtras({});
    expect(await counter.activeDhikr(), electronicDhikr);
    expect((await counter.snapshotCounts(day)).first, (0, 1));
  });

  test('prayer tasbeeh commits once across app and launcher only after all four quotas', () async {
    final db = await openNewInMemoryDatabase();
    addTearDown(db.close);
    final day = DateTime(2026, 12, 31, 14);
    final counter = ElectronicTasbeehStore(databaseProvider: () async => db);
    final worship = DailyWorshipStore(databaseProvider: () async => db);
    final goals = await counter.roundTargets();
    expect(electronicDhikr.take(4).map((d) => d.$1), requiredDhikr);
    expect(tasbeehChoices, [3, 7, 10, 33, 50, 100]);
    await expectLater(
      counter.saveRoundTargets({...goals, 'salawat': 2}),
      throwsArgumentError,
    );
    for (final id in requiredDhikr) {
      goals[id] = id == 'salawat' ? 7 : 3;
    }
    await counter.saveRoundTargets(goals);
    for (final id in [...requiredDhikr, 'tahlil']) {
      for (int n = 0; n < (id == 'salawat' ? 6 : 3); n++) {
        expect(await counter.increment(day, id, prayer: 'dhuhr'), isFalse);
      }
    }
    expect(
      (await worship.readDay(day))['dhuhr_tasbeeh']?['completed'],
      isNot(true),
    );
    final event = {
      'id': 'bead',
      'at': day.millisecondsSinceEpoch,
      'dhikrId': 'salawat',
      'prayer': 'dhuhr',
    };
    expect(await counter.applyWidgetActions([event, event]), ['bead']);
    expect(await counter.applyWidgetActions([event]), isEmpty);
    expect((await worship.readDay(day))['dhuhr_tasbeeh']?['completed'], isTrue);
    expect(await counter.sessionComplete(day, 'dhuhr'), isTrue);
    expect(await counter.sessionComplete(day, 'asr'), isFalse);
    expect(
      await counter.sessionComplete(day.add(const Duration(days: 1)), 'dhuhr'),
      isFalse,
    );
    expect(await counter.increment(day, 'salawat', prayer: 'dhuhr'), isFalse);
    expect((await counter.sessions(day))['dhuhr']?['salawat'], 7);
    expect((await counter.sessions(day))['asr']?['salawat'], 0);
  });
  test('each dhikr has its own persisted round and the daily count survives selection', () async {
    final db = await openNewInMemoryDatabase();
    addTearDown(db.close);
    ElectronicTasbeehStore fresh() =>
        ElectronicTasbeehStore(databaseProvider: () async => db);
    final goals = await fresh().roundTargets();
    expect(goals.length, electronicDhikr.length);
    expect(goals.values, everyElement(33));
    goals['subhan_allah'] = 3;
    await fresh().saveRoundTargets(goals);
    final day = DateTime(2026, 12, 31);
    await fresh().increment(day, 'subhan_allah');
    await fresh().incrementFromWidget(day, 'subhan_allah', 'press');
    await fresh().incrementFromWidget(day, 'subhan_allah', 'press');
    await fresh().select('alhamdulillah');
    expect(await fresh().selectedIndex(), 1);
    final change = {
      'id': 'arrow',
      'at': day.millisecondsSinceEpoch,
      'selected': 'allahu_akbar',
    };
    expect(await fresh().applyWidgetActions([change, change]), ['arrow']);
    expect(await fresh().selectedIndex(), 2);
    final counts = await fresh().snapshotCounts(day);
    expect(counts[0], (2, 2));
    expect(counts[2], (0, 2));
    expect(await fresh().readCounts(day, 'alhamdulillah'), (0, 2));
    expect(await fresh().readCounts(day, 'subhan_allah'), (2, 2));
    expect(await fresh().roundTargets(), goals);
    await expectLater(
      fresh().saveRoundTargets({...goals, 'tahlil': 0}),
      throwsArgumentError,
    );
  });

  test(
    'reading portions preserve the Fatiha and short surahs and stop at the end',
    () async {
      const lengths = [7, 286, 4, 3];
      expect(QuranProgramStore.portion(0, lengths, 5), 7);
      expect(QuranProgramStore.portion(7, lengths, 5), 5);
      expect(QuranProgramStore.portion(292, lengths, 5), 1);
      expect(QuranProgramStore.portion(293, lengths, 5), 4);
      expect(QuranProgramStore.portion(297, lengths, 5), 3);
      expect(QuranProgramStore.portion(300, lengths, 5), 0);
      expect(QuranProgramStore.portion(0, lengths, 20, full: true), 20);
      expect(QuranProgramStore.portion(275, lengths, 20, full: true), 22);
      final db = await openNewInMemoryDatabase();
      addTearDown(db.close);
      final store = QuranProgramStore(databaseProvider: () async => db);
      await store.saveAmount(8);
      await store.saveAmount(40, full: true);
      expect(await store.readAmount(), 8);
      expect(await store.readAmount(full: true), 40);
      final day = DateTime(2026, 12, 31);
      final first = await store.openSession(
        localDate: day,
        prayerId: 'fajr',
        amount: 5,
        totalAyahs: 300,
        lengths: lengths,
      );
      expect(first['end_index'], 7);
      expect(await store.readCursor(), 0);
      expect(
        await store.completeSession(localDate: day, prayerId: 'fajr'),
        true,
      );
      final worship = DailyWorshipStore(databaseProvider: () async => db);
      expect((await worship.readDay(day))['fajr_quran']?['completed'], isTrue);
      expect(
        (await worship.readDay(day))['morning_quran']?['completed'],
        isNot(true),
      );
      expect(
        await store.completeSession(localDate: day, prayerId: 'fajr'),
        isFalse,
      );
      final second = await store.openSession(
        localDate: day,
        prayerId: 'morning',
        amount: 40,
        totalAyahs: 300,
        lengths: lengths,
      );
      expect(second['start_index'], 7);
      expect(second['end_index'], 47);
      expect(await store.readCursor(), 7);
    },
  );

  test(
    'removing Quran cards retains order and settings from previous installs',
    () async {
      final db = await openNewInMemoryDatabase();
      addTearDown(db.close);
      await stringMapStoreFactory
          .store(LocalStores.preferences)
          .record('in-app-widget-layout:v1')
          .put(db, {
            'entries': [
              for (final id in [
                'quran',
                'ramadan',
                'tasbeeh',
                'quran_program',
                'worship',
              ])
                {'key': id, 'theme': 'dark', 'visible': id != 'worship'},
            ],
          });
      final layout = await InAppWidgetLayoutStore(
        databaseProvider: () async => db,
      ).read();
      expect(layout.entries.map((e) => e.key), ['ramadan', 'worship']);
      expect(layout.entries[1].visible, false);
      expect(layout.entries[1].theme, 'dark');
    },
  );
}
