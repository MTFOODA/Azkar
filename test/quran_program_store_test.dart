import 'package:azkar/features/quran/data/quran_program_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'unfinished sessions resume and completion advances exactly once',
    () async {
      final database = await openNewInMemoryDatabase();
      addTearDown(database.close);
      final store = QuranProgramStore(databaseProvider: () async => database);
      final date = DateTime(2026, 12, 29);

      final first = await store.openSession(
        localDate: date,
        prayerId: 'fajr',
        amount: 5,
        totalAyahs: 6236,
      );
      final resumed = await store.openSession(
        localDate: date,
        prayerId: 'dhuhr',
        amount: 8,
        totalAyahs: 6236,
      );
      expect(resumed['prayer'], 'fajr');
      expect(resumed['start_index'], first['start_index']);
      expect(
        await store.completeSession(localDate: date, prayerId: 'fajr'),
        isTrue,
      );
      expect(
        await store.completeSession(localDate: date, prayerId: 'fajr'),
        isFalse,
      );
      expect(await store.readCursor(), 5);
      final history = await store.readCompletedSessions();
      expect(history, hasLength(1));
      expect(history.single['prayer'], 'fajr');
      expect(history.single['completed'], isTrue);

      final next = await store.openSession(
        localDate: date,
        prayerId: 'dhuhr',
        amount: 8,
        totalAyahs: 6236,
      );
      expect(next['start_index'], 5);
      expect(next['end_index'], 13);
    },
  );

  test('the last reading session stops at Quran ayah 6236', () async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    final store = QuranProgramStore(databaseProvider: () async => database);
    await stringMapStoreFactory
        .store('quran_program')
        .record('sequential_cursor')
        .put(database, {'next_index': 6234});
    final db = await store.readCursor();
    final session = await store.openSession(
      localDate: DateTime(2026, 12, 29),
      prayerId: 'isha',
      amount: 10,
      totalAyahs: 6236,
    );
    expect(db, 6234);
    expect(session['end_index'], 6236);
  });
}
