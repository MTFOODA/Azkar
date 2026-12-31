import '../../worship/data/daily_worship_store.dart';
import '../../worship/domain/daily_worship_progress.dart';

import 'package:flutter/services.dart';

import 'quran_dataset_repository.dart';

import 'package:sembast/sembast.dart';

import '../../../core/storage/local_database.dart';

/// Arabic documentation: يحفظ مؤشر برنامج القراءة وجلساته محلياً.
class QuranProgramStore {
  QuranProgramStore({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? LocalDatabase.instance;

  final Future<Database> Function() _databaseProvider;
  static const _storeName = 'quran_program';
  static const _cursorKey = 'sequential_cursor';
  static const _cycleKey = 'cycle_number';
  StoreRef<String, Map<String, Object?>> get _store =>
      stringMapStoreFactory.store(_storeName);

  Future<void> publishNextPortion() async {
    try {
      final index = await QuranDatasetRepository().surahIndex();
      final pending = await pendingSession();
      final amount = await readAmount();
      final count = portion(
        await readCursor(),
        index.map((s) => s.ayahCount),
        pending == null ||
                const {'morning', 'evening'}.contains(pending['prayer'])
            ? amount
            : (pending['end_index'] as int) - (pending['start_index'] as int),
      );
      await const MethodChannel('azkar/home_widget')
          .invokeMethod<void>('nextWirdCount', count);
    } on MissingPluginException {
      // The background action receiver only runs on Android.
    } on PlatformException {
      // Reading must remain available when the launcher is unavailable.
    }
  }

  Future<int> readAmount({bool full = false}) async {
    final row = await _store.record('amounts').get(await _databaseProvider());
    final n = row?[full ? 'full' : 'prayer'];
    return n is int &&
            (full ? [20, 40, 60, 100].contains(n) : n >= 5 && n <= 10)
        ? n
        : full
        ? 20
        : 5;
  }

  Future<void> saveAmount(int count, {bool full = false}) async {
    if (full ? ![20, 40, 60, 100].contains(count) : count < 5 || count > 10) {
      throw ArgumentError.value(count);
    }
    await _store.record('amounts').put(await _databaseProvider(), {
      (full ? 'full' : 'prayer'): count,
    }, merge: true);
  }

  /// Keep a short surah together and stop a prayer portion at a surah boundary.
  static int portion(
    int cursor,
    Iterable<int> lengths,
    int amount, {
    bool full = false,
  }) {
    if (cursor < 0 || amount < 1) throw ArgumentError();
    var offset = cursor;
    var count = 0;
    for (final length in lengths) {
      if (offset >= length) {
        offset -= length;
        continue;
      }
      final available = length - offset;
      if (!full) return length <= 10 ? available : amount.clamp(1, available);
      if (count + available >= amount) {
        return length <= 10 ? count + available : amount;
      }
      count += available;
      offset = 0;
    }
    return count;
  }

  /// Arabic documentation: يعيد موضع الآية التالية للبرنامج المتسلسل.
  Future<int> readCursor() async {
    final db = await _databaseProvider();
    final value = await _store.record(_cursorKey).get(db);
    return (value?['next_index'] as num?)?.toInt() ?? 0;
  }

  Future<List<Map<String, Object?>>> readCompletedSessions({
    int limit = 20,
  }) async {
    if (limit < 1) return const [];
    final rows = await _store.find(
      await _databaseProvider(),
      finder: Finder(
        filter: Filter.equals('completed', true),
        sortOrders: [SortOrder('completed_at', false)],
        limit: limit,
      ),
    );
    return List.unmodifiable(
      rows.map((row) => Map<String, Object?>.from(row.value)),
    );
  }

  /// تُقرأ الجلسة المعلّقة من دون فتح جلسة جديدة أو تغيير المؤشر.
  Future<Map<String, Object?>?> pendingSession() async {
    final rows = await _store.find(
      await _databaseProvider(),
      finder: Finder(
        filter: Filter.equals('completed', false),
        sortOrders: [SortOrder('created_at')],
        limit: 1,
      ),
    );
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.first.value);
  }

  /// Arabic documentation: ينشئ جلسة ثابتة أو يعيد الجلسة السابقة.
  Future<Map<String, Object?>> openSession({
    required DateTime localDate,
    required String prayerId,
    required int amount,
    required int totalAyahs,
    Iterable<int>? lengths,
  }) async {
    final db = await _databaseProvider();
    final day =
        '${localDate.year.toString().padLeft(4, '0')}-${localDate.month.toString().padLeft(2, '0')}-${localDate.day.toString().padLeft(2, '0')}';
    final cycle = await _store.record(_cycleKey).get(db);
    final cycleNumber = (cycle?['value'] as num?)?.toInt() ?? 0;
    final key = 'session:$cycleNumber:$day:$prayerId';
    final record = _store.record(key);
    final pending = await pendingSession();
    if (pending != null) {
      if (lengths == null) return pending;
      final start = pending['start_index'] as int;
      final old = (pending['end_index'] as int) - start;
      final pendingKey =
          "session:$cycleNumber:${pending['date']}:${pending['prayer']}";
      final full = prayerId == 'morning' || prayerId == 'evening';
      // An unfinished portion and the new request start at the same cursor.
      // Transfer that position without awarding completion to the old request.
      final same = pendingKey == key;
      final desired = portion(start, lengths, same ? old : amount, full: full);
      if (same && desired <= old) return pending;
      return db.transaction((txn) async {
        final current = await _store.record(pendingKey).get(txn);
        if (current == null ||
            current['completed'] == true ||
            current['start_index'] != start) {
          return pending;
        }
        if (!same && await record.get(txn) != null) return pending;
        final changed = {
          ...pending,
          'prayer': prayerId,
          'date': day,
          'end_index': start + desired,
        };
        if (!same) await _store.record(pendingKey).delete(txn);
        await record.put(txn, changed);
        return changed;
      });
    }
    final existing = await record.get(db);
    if (existing != null) return Map<String, Object?>.from(existing);
    final cursor = await readCursor();
    final session = <String, Object?>{
      'date': day,
      'prayer': prayerId,
      'start_index': cursor,
      'end_index':
          (cursor +
                  (lengths == null
                      ? amount
                      : portion(
                          cursor,
                          lengths,
                          amount,
                          full: prayerId == 'morning' || prayerId == 'evening',
                        )))
              .clamp(0, totalAyahs),
      'completed': false,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    };
    await record.put(db, session);
    return session;
  }

  /// Arabic documentation: يؤكد الجلسة مرة واحدة ثم يقدّم المؤشر المتسلسل.
  Future<bool> completeSession({
    required DateTime localDate,
    required String prayerId,
  }) async {
    final db = await _databaseProvider();
    final day =
        '${localDate.year.toString().padLeft(4, '0')}-${localDate.month.toString().padLeft(2, '0')}-${localDate.day.toString().padLeft(2, '0')}';
    final cycle = await _store.record(_cycleKey).get(db);
    final cycleNumber = (cycle?['value'] as num?)?.toInt() ?? 0;
    final key = 'session:$cycleNumber:$day:$prayerId';
    final record = _store.record(key);
    return db.transaction((txn) async {
      final session = await record.get(txn);
      if (session == null || session['completed'] == true) return false;
      final start = (session['start_index'] as num).toInt();
      final end = (session['end_index'] as num).toInt();
      final cursor = await _store.record(_cursorKey).get(txn);
      final current = (cursor?['next_index'] as num?)?.toInt() ?? 0;
      if (start != current) return false;
      await record.put(txn, {
        ...session,
        'completed': true,
        'completed_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _store.record(_cursorKey).put(txn, {'next_index': end});
      final goal = '${prayerId}_quran';
      if (WorshipGoals.forDay(localDate).contains(goal)) {
        await DailyWorshipStore.markInTransaction(txn, localDate, goal);
      }
      return true;
    });
  }

  /// Arabic documentation: يبدأ دورة جديدة بعد تأكيد المستخدم.
  Future<void> startNewCycle() async {
    final db = await _databaseProvider();
    await db.transaction((txn) async {
      final current = await _store.record(_cycleKey).get(txn);
      final number = (current?['value'] as num?)?.toInt() ?? 0;
      await _store.record(_cycleKey).put(txn, {'value': number + 1});
      await _store.record(_cursorKey).put(txn, {'next_index': 0});
    });
  }
}
