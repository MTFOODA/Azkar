import 'package:azkar/features/tasbeeh/data/electronic_tasbeeh_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('haptics preference persists locally', () async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    final store = ElectronicTasbeehStore(
      databaseProvider: () async => database,
    );
    expect(await store.readHapticsEnabled(), isFalse);
    await store.writeHapticsEnabled(true);
    expect(await store.readHapticsEnabled(), isTrue);
  });

  test(
    'rapid increments are retained and each reset baseline is independent',
    () async {
      final database = await openNewInMemoryDatabase();
      addTearDown(database.close);
      final store = ElectronicTasbeehStore(
        databaseProvider: () async => database,
      );
      final day = DateTime(2026, 12, 29);
      await Future.wait(
        List.generate(100, (_) => store.increment(day, 'subhan')),
      );
      expect(await store.readCounts(day, 'subhan'), (100, 100));

      await store.resetDhikr(day, 'subhan');
      expect(await store.readCounts(day, 'subhan'), (0, 100));
      await store.increment(day, 'alhamdulillah');
      expect(await store.readCounts(day, 'alhamdulillah'), (1, 101));

      await store.resetDailyTotal(day);
      expect(await store.readCounts(day, 'alhamdulillah'), (1, 0));
      await store.increment(day, 'subhan');
      expect(await store.readCounts(day, 'subhan'), (1, 1));
      expect(
        await store.readCounts(day.add(const Duration(days: 1)), 'subhan'),
        (0, 0),
      );
      expect((await store.readDailyHistory())['2026-12-29'], 1);
    },
  );

  test('native Tasbeeh action IDs are applied once across retries', () async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    final store = ElectronicTasbeehStore(databaseProvider: () async => database);
    final day = DateTime(2026, 12, 29);

    expect(await store.incrementFromWidget(day, 'subhan', 'native-action-1'), isTrue);
    expect(await store.incrementFromWidget(day, 'subhan', 'native-action-1'), isFalse);
    expect(await store.readCounts(day, 'subhan'), (1, 1));
  });
}
