import 'package:sembast/sembast.dart';

import '../../../core/storage/local_database.dart';

/// Persists stable Quran locations and bookmarks in the visitor's local store.
class QuranReadingStore {
  QuranReadingStore({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? LocalDatabase.instance;

  final Future<Database> Function() _databaseProvider;
  static const _positionStoreName = 'quran_reading_positions';
  static const _bookmarkStoreName = 'quran_bookmarks';
  static const _generalPositionKey = 'general';
  static const _fontScaleKey = 'reader_font_scale';

  StoreRef<String, Map<String, Object?>> get _positions =>
      stringMapStoreFactory.store(_positionStoreName);
  StoreRef<String, Map<String, Object?>> get _bookmarks =>
      stringMapStoreFactory.store(_bookmarkStoreName);

  /// Arabic documentation: يحفظ موضع القراءة بمعرّف السورة والآية.
  Future<void> savePosition(int surah, int ayah) async {
    final database = await _databaseProvider();
    await _positions.record(_generalPositionKey).put(database, {
      'surah': surah,
      'ayah': ayah,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Arabic documentation: يعيد موضع القراءة المحفوظ أو أول آية.
  Future<(int, int)> readPosition() async {
    final database = await _databaseProvider();
    final value = await _positions.record(_generalPositionKey).get(database);
    return (
      (value?['surah'] as num?)?.toInt() ?? 1,
      (value?['ayah'] as num?)?.toInt() ?? 1,
    );
  }

  /// Arabic documentation: يحفظ حجم خط القارئ محلياً ضمن الحدود المدعومة.
  Future<double> readFontScale() async {
    final database = await _databaseProvider();
    final value = await _positions.record(_fontScaleKey).get(database);
    final scale = (value?['scale'] as num?)?.toDouble() ?? 1;
    return scale.clamp(0.75, 1.5).toDouble();
  }

  /// Arabic documentation: يثبت نسبة حجم الخط بين فتحات القارئ.
  Future<void> saveFontScale(double scale) async {
    if (!scale.isFinite || scale < 0.75 || scale > 1.5) {
      throw ArgumentError.value(scale, 'scale');
    }
    final database = await _databaseProvider();
    await _positions.record(_fontScaleKey).put(database, {'scale': scale});
  }

  /// Arabic documentation: يغيّر حالة حفظ آية محددة دون تكرارها.
  Future<bool> toggleBookmark(int surah, int ayah) async {
    final database = await _databaseProvider();
    final key = '$surah:$ayah';
    final record = _bookmarks.record(key);
    final existing = await record.get(database);
    if (existing != null) {
      await record.delete(database);
      return false;
    }
    await record.put(database, {
      'surah': surah,
      'ayah': ayah,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    return true;
  }

  /// Arabic documentation: يعرض الإشارات المرجعية بترتيب المصحف.
  Future<List<(int, int)>> readBookmarks() async {
    final database = await _databaseProvider();
    final records = await _bookmarks.find(database);
    final result = records
        .map(
          (record) => (
            (record.value['surah'] as num).toInt(),
            (record.value['ayah'] as num).toInt(),
          ),
        )
        .toList();
    result.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    return result;
  }
}
