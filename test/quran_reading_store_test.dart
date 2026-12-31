import 'package:azkar/features/quran/data/quran_dataset_repository.dart';
import 'package:azkar/features/quran/data/quran_reading_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'reader position and multiple bookmarks persist with stable ayah IDs',
    () async {
      final database = await openNewInMemoryDatabase();
      addTearDown(database.close);
      final store = QuranReadingStore(databaseProvider: () async => database);

      await store.savePosition(2, 255);
      expect(await store.readPosition(), (2, 255));
      expect(await store.toggleBookmark(1, 1), isTrue);
      expect(await store.toggleBookmark(2, 255), isTrue);
      expect(await store.readBookmarks(), [(1, 1), (2, 255)]);
      expect(await store.toggleBookmark(1, 1), isFalse);
      expect(await store.readBookmarks(), [(2, 255)]);
      expect(await store.readFontScale(), 1);
      await store.saveFontScale(1.2);
      expect(await store.readFontScale(), 1.2);
    },
  );

  test(
    'Quran search uses a derived key and returns canonical ayah IDs',
    () async {
      final dataset = await QuranDatasetRepository().dataset();
      final results = dataset.searchAyahs('الرحمن الرحيم');
      expect(results, isNotEmpty);
      expect(results.first, (1, 1));
      expect(dataset.ayahText(1, 1), contains('ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'));
    },
  );
}
