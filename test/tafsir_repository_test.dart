import 'package:azkar/features/quran/data/tafsir_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'external Tafsir source is identified without claiming a bundled license',
    () async {
      final sources = await const ExternalTafsirRepository().availableSources();
      expect(sources, hasLength(1));
      expect(sources.single.id, 'ksu-electronic-mushaf');
      expect(sources.single.uri.host, 'quran.ksu.edu.sa');
      expect(sources.single.redistributionVerified, isFalse);
    },
  );
}
