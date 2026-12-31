import 'package:sembast/sembast.dart';

import '../../../core/storage/local_database.dart';
import '../domain/daily_worship_progress.dart';

/// Arabic documentation: يحفظ أهداف القرآن والتسبيح وحالات عدم الانطباق محلياً.
class DailyWorshipStore {
  DailyWorshipStore({Future<Database> Function()? databaseProvider})
    : _databaseProvider = databaseProvider ?? LocalDatabase.instance;

  final Future<Database> Function() _databaseProvider;
  StoreRef<String, Map<String, Object?>> get _store =>
      stringMapStoreFactory.store('daily_worship_goals');

  String _key(DateTime date, String goal) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}:$goal';

  static Future<void> markInTransaction(
    Transaction txn,
    DateTime date,
    String goal,
  ) async {
    final store = DailyWorshipStore();
    final key = store._key(date, goal);
    final record = store._store.record(key);
    final old = await record.get(txn);
    if (old?['not_applicable'] == true || old?['completed'] == true) return;
    await record.put(txn, {
      'goal': goal,
      'date': key.substring(0, 10),
      'completed': true,
      'completed_at': DateTime.now().toUtc().toIso8601String(),
    }, merge: true);
  }

  /// Arabic documentation: يقرأ أهداف اليوم بما فيها الكهف يوم الجمعة.
  Future<Map<String, Map<String, Object?>>> readDay(DateTime date) async {
    final db = await _databaseProvider();
    final result = <String, Map<String, Object?>>{};
    for (final goal in WorshipGoals.forDay(date)) {
      result[goal] = await _store.record(_key(date, goal)).get(db) ?? const {};
    }
    return result;
  }

  /// Arabic documentation: يبدّل الإتمام يدوياً مع حفظ توقيته.
  Future<void> setCompleted(DateTime date, String goal, bool completed) async {
    final db = await _databaseProvider();
    final key = _key(date, goal);
    final old = await _store.record(key).get(db) ?? const {};
    await _store.record(key).put(db, {
      ...old,
      'date': key.substring(0, 10),
      'goal': goal,
      'completed': completed,
      'completed_at': completed
          ? DateTime.now().toUtc().toIso8601String()
          : null,
    });
  }

  /// Arabic documentation: يحدّد استثناء المستخدم دون حذف سجل الإتمام.
  Future<void> setNotApplicable(DateTime date, String goal, bool value) async {
    final db = await _databaseProvider();
    final key = _key(date, goal);
    final old = await _store.record(key).get(db) ?? const {};
    await _store.record(key).put(db, {
      ...old,
      'date': key.substring(0, 10),
      'goal': goal,
      'not_applicable': value,
    });
  }

  /// Arabic documentation: يعيد أيام أهداف القرآن المسجلة للإحصاءات.
  Future<Map<String, Map<String, Map<String, Object?>>>> readAllDays() async {
    final db = await _databaseProvider();
    final rows = await _store.find(db);
    final result = <String, Map<String, Map<String, Object?>>>{};
    for (final row in rows) {
      final date = row.value['date'];
      final goal = row.value['goal'];
      if (date is! String || goal is! String) continue;
      result.putIfAbsent(date, () => {})[goal] = Map<String, Object?>.from(
        row.value,
      );
    }
    return result;
  }
}
