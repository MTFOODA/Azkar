import 'package:flutter_test/flutter_test.dart';
import 'package:azkar/features/quran/data/quran_dataset_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('تعاد جميع الآيات حرفيا بعد فصل افتتاح السورة', () async {
    final d = await QuranDatasetRepository().dataset();
    expect(d.ayahCount, 6236);
    for (final s in d.surahs) {
      final n = s.number;
      final opening = d.openingBasmala(n);
      expect(
        opening,
        n == 1 || n == 9 ? isNull : isNotNull,
        reason: 'surah $n',
      );
      for (var i = 1; i <= s.ayahCount; i++) {
        final body = d.verseBody(n, i)!;
        expect(body, isNotEmpty);
        expect(
          i == 1 && opening != null ? '$opening $body' : body,
          d.ayahText(n, i),
        );
      }
    }
    expect(d.verseBody(112, 1), startsWith('قُلْ'));
    expect(
      d.searchAyahs('بسم الله الرحمن الرحيم'),
      containsAll([(1, 1), (27, 30)]),
    );
    expect(d.searchAyahs('بسم الله الرحمن الرحيم'), isNot(contains((112, 1))));
  });
}
