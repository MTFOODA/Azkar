import '../../home_widget/data/native_widget_bridge.dart';

import 'package:flutter/services.dart';

import '../../worship/domain/daily_worship_progress.dart';
import '../../worship/data/daily_worship_store.dart';

import 'package:sembast/sembast.dart';

import '../../../core/storage/local_database.dart';

/// Arabic documentation: يحفظ زيادات التسبيح وخطوط التصفير في معاملة واحدة.
class ElectronicTasbeehStore {
  final String owner;
  ElectronicTasbeehStore({
    this.owner = 'local',
    Future<Database> Function()? databaseProvider,
  }) : _databaseProvider = databaseProvider ?? LocalDatabase.instance;

  final Future<Database> Function() _databaseProvider;
  StoreRef<String, Map<String, Object?>> get _events =>
      stringMapStoreFactory.store('tasbeeh_increment_events');
  StoreRef<String, Map<String, Object?>> get _meta =>
      stringMapStoreFactory.store('tasbeeh_counter_baselines');

  Future<List<(String, String)>> activeDhikr() async {
    final prefs = await _meta
        .record('extras:$owner')
        .get(await _databaseProvider());
    return [
      ...electronicDhikr,
      for (final d in optionalDhikr)
        if (prefs?[d.$1] == true) d,
    ];
  }

  Future<void> setExtras(Set<String> ids) async {
    await _meta.record('extras:$owner').put(await _databaseProvider(), {
      for (final d in optionalDhikr) d.$1: ids.contains(d.$1),
    });
  }

  Future<Map<String, int>> roundTargets() async {
    final saved = await _meta
        .record('round_targets')
        .get(await _databaseProvider());
    return {
      for (final d in await activeDhikr())
        d.$1: switch (saved?[d.$1]) {
          final int n when tasbeehChoices.contains(n) => n,
          _ => 33,
        },
    };
  }

  Future<void> saveRoundTargets(Map<String, int> values) async {
    if ((await activeDhikr()).any(
      (d) =>
          !values.containsKey(d.$1) || !tasbeehChoices.contains(values[d.$1]),
    )) {
      throw ArgumentError('Invalid round size');
    }
    await _meta
        .record('round_targets')
        .put(await _databaseProvider(), values, merge: true);
  }

  String _sessionKey(DateTime date, String prayer) =>
      'session:$owner:${_day(date)}:$prayer';

  Future<Map<String, Map<String, int>>> sessions(DateTime date) async {
    final db = await _databaseProvider();
    final result = <String, Map<String, int>>{};
    for (final p in WorshipGoals.prayers.keys) {
      final saved = await _meta.record(_sessionKey(date, p)).get(db);
      result[p] = {for (final id in requiredDhikr) id: saved?[id] as int? ?? 0};
    }
    return result;
  }

  /// A separate counter for each prayer, including launcher taps imported later.
  /// The daily mark and the final repetition are committed together.
  Future<bool> _recordSession(
    Transaction txn,
    DateTime date,
    String? prayer,
    String dhikr,
  ) async {
    if (prayer == null ||
        !WorshipGoals.prayers.containsKey(prayer) ||
        !requiredDhikr.contains(dhikr)) {
      return false;
    }
    final record = _meta.record(_sessionKey(date, prayer));
    final values = <String, Object?>{...?await record.get(txn)};
    if (values['finished'] == true) return false;
    final targets = await _meta.record('round_targets').get(txn);
    int target(String id) =>
        tasbeehChoices.contains(targets?[id]) ? targets![id] as int : 33;
    final count = values[dhikr] as int? ?? 0;
    if (count < target(dhikr)) values[dhikr] = count + 1;
    final done = requiredDhikr.every(
      (id) => (values[id] as int? ?? 0) >= target(id),
    );
    if (done) {
      values['finished'] = true;
      await DailyWorshipStore.markInTransaction(txn, date, '${prayer}_tasbeeh');
    }
    await record.put(txn, values);
    return done;
  }

  Future<bool> sessionComplete(DateTime date, String prayer) async =>
      (await _meta
          .record(_sessionKey(date, prayer))
          .get(await _databaseProvider()))?['finished'] ==
      true;

  Future<void> choosePrayer(
    DateTime date,
    String? prayer,
    String? window,
  ) async {
    await _meta.record('chosen:$owner').put(await _databaseProvider(), {
      'date': _day(date),
      'prayer': prayer,
      'window': window,
    });
  }

  Future<String?> currentWindow() async {
    try {
      final p = await NativeWidgetBridge.defaultChannel.invokeMethod<String>(
        'currentTasbeehPrayer',
      );
      if (WorshipGoals.prayers.containsKey(p)) return p;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
    return null;
  }

  Future<String?> chosenPrayer(DateTime date, String? window) async {
    final choice = await _meta
        .record('chosen:$owner')
        .get(await _databaseProvider());
    if (choice?['date'] == _day(date) &&
        choice?['window'] == window &&
        WorshipGoals.prayers.containsKey(choice?['prayer'])) {
      return choice!['prayer'] as String;
    }
    return window;
  }

  Future<Map<String, Object?>> sessionDetails(DateTime date) async {
    final window = await currentWindow();
    return {
      'sessions': await sessions(date),
      'window': window,
      'prayer': await chosenPrayer(date, window),
      'finished': [
        for (final p in WorshipGoals.prayers.keys)
          if (await sessionComplete(date, p)) p,
      ],
    };
  }

  Future<int> selectedIndex() async {
    final id = (await _meta
        .record('selected')
        .get(await _databaseProvider()))?['id'];
    final active = await activeDhikr();
    return active.indexWhere((d) => d.$1 == id).clamp(0, active.length - 1);
  }

  Future<void> select(String id) async {
    if (allDhikr.any((e) => e.$1 == id)) {
      await _meta.record('selected').put(await _databaseProvider(), {'id': id});
    }
  }

  String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// Arabic documentation: يسجل نقرة واحدة تسلسلياً لمنع فقد الزيادات السريعة.
  Future<bool> increment(
    DateTime date,
    String dhikrId, {
    String? prayer,
  }) async {
    final db = await _databaseProvider();
    return db.transaction((txn) async {
      final sequenceRecord = _meta.record('sequence');
      final sequenceData = await sequenceRecord.get(txn);
      final sequence = ((sequenceData?['value'] as num?)?.toInt() ?? 0) + 1;
      await sequenceRecord.put(txn, {'value': sequence});
      await _events.record('event:$sequence').put(txn, {
        'sequence': sequence,
        'date': _day(date),
        'dhikr': dhikrId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'prayer': ?prayer,
      });
      return _recordSession(txn, date, prayer, dhikrId);
    });
  }

  /// Arabic documentation: يطبق أمر ويدجت ذا معرّف ثابت مرة واحدة داخل معاملة.
  Future<bool> incrementFromWidget(
    DateTime date,
    String dhikrId,
    String externalEventId,
  ) async {
    final eventId = externalEventId.trim();
    if (eventId.isEmpty || eventId.length > 128) {
      throw ArgumentError.value(externalEventId, 'externalEventId');
    }
    return (await applyWidgetActions([
      {'id': eventId, 'at': date.millisecondsSinceEpoch, 'dhikrId': dhikrId},
    ])).isNotEmpty;
  }

  /// Acknowledge only committed events. Selection events never add a bead.
  Future<List<String>> applyWidgetActions(
    Iterable<Map<String, Object?>> actions,
  ) async {
    final db = await _databaseProvider();
    final allowed = allDhikr.map((d) => d.$1).toSet();
    return db.transaction((txn) async {
      final record = _meta.record('sequence');
      var sequence = ((await record.get(txn))?['value'] as num?)?.toInt() ?? 0;
      final accepted = <String>[];
      String? selection;
      for (final event in actions) {
        final id = event['id'],
            at = event['at'],
            dhikr = event['dhikrId'],
            next = event['selected'];
        if (id is! String ||
            id.isEmpty ||
            id.length > 128 ||
            at is! int ||
            (dhikr == null && !allowed.contains(next)) ||
            (dhikr != null && (dhikr is! String || dhikr.trim().isEmpty))) {
          continue;
        }
        final external = _meta.record('widget_event:$id');
        if (await external.get(txn) != null) continue;
        if (dhikr != null) {
          sequence++;
          final date = DateTime.fromMillisecondsSinceEpoch(at);
          await _events.record('event:$sequence').put(txn, {
            'sequence': sequence,
            'date': _day(date),
            'dhikr': dhikr,
            'created_at': date.toUtc().toIso8601String(),
            if (event['prayer'] is String) 'prayer': event['prayer'],
          });
          if (event['prayer'] is String && dhikr is String) {
            await _recordSession(txn, date, event['prayer'] as String, dhikr);
          }
        }
        if (next is String && allowed.contains(next)) selection = next;
        await external.put(txn, {'sequence': sequence});
        accepted.add(id);
      }
      if (accepted.isNotEmpty) await record.put(txn, {'value': sequence});
      if (selection != null) {
        await _meta.record('selected').put(txn, {'id': selection});
      }
      return accepted;
    });
  }

  /// Read the day's totals in one pass even after hundreds of launcher taps.
  Future<List<(int, int)>> snapshotCounts(DateTime date) async {
    final db = await _databaseProvider();
    final day = _day(date);
    final active = await activeDhikr();
    return db.transaction((txn) async {
      final totalStart =
          (await _meta.record('total:$day').get(txn))?['sequence'] as int? ?? 0;
      final baselines = <String, int>{};
      final counts = <String, int>{};
      for (final d in active) {
        baselines[d.$1] =
            (await _meta.record('dhikr:$day:${d.$1}').get(txn))?['sequence']
                as int? ??
            0;
      }
      var total = 0;
      for (final row in await _events.find(
        txn,
        finder: Finder(filter: Filter.equals('date', day)),
      )) {
        final id = row.value['dhikr'] as String;
        final n = row.value['sequence'] as int;
        if (n > totalStart) total++;
        if (n > (baselines[id] ?? 0)) {
          counts[id] = (counts[id] ?? 0) + 1;
        }
      }
      return [for (final d in active) (counts[d.$1] ?? 0, total)];
    });
  }

  /// Arabic documentation: يعيد عداد الذكر والمجموع بعد تطبيق خطّي التصفير.
  Future<(int, int)> readCounts(DateTime date, String dhikrId) async {
    final db = await _databaseProvider();
    final day = _day(date);
    final dhikrBaseline = await _meta.record('dhikr:$day:$dhikrId').get(db);
    final totalBaseline = await _meta.record('total:$day').get(db);
    final dhikrStart = (dhikrBaseline?['sequence'] as num?)?.toInt() ?? 0;
    final totalStart = (totalBaseline?['sequence'] as num?)?.toInt() ?? 0;
    var dhikrCount = 0;
    var total = 0;
    for (final row in await _events.find(db)) {
      final event = row.value;
      if (event['date'] != day) continue;
      final sequence = (event['sequence'] as num).toInt();
      if (sequence > totalStart) total++;
      if (event['dhikr'] == dhikrId && sequence > dhikrStart) dhikrCount++;
    }
    return (dhikrCount, total);
  }

  /// Arabic documentation: يصفر الذكر الحالي ظاهرياً مع إبقاء أحداثه التاريخية.
  Future<void> resetDhikr(
    DateTime date,
    String dhikrId, {
    String? prayer,
  }) async {
    final db = await _databaseProvider();
    await db.transaction((txn) async {
      final sequence = await _meta.record('sequence').get(txn);
      if (prayer != null && requiredDhikr.contains(dhikrId)) {
        final record = _meta.record(_sessionKey(date, prayer));
        if ((await record.get(txn))?['finished'] != true) {
          await record.put(txn, {dhikrId: 0}, merge: true);
        }
      }
      await _meta.record('dhikr:${_day(date)}:$dhikrId').put(txn, {
        'sequence': (sequence?['value'] as num?)?.toInt() ?? 0,
      });
    });
  }

  /// Arabic documentation: يصفر مجموع اليوم فقط دون مسح أحداث العد.
  Future<void> resetDailyTotal(DateTime date) async {
    final db = await _databaseProvider();
    await db.transaction((txn) async {
      final sequence = await _meta.record('sequence').get(txn);
      await _meta.record('total:${_day(date)}').put(txn, {
        'sequence': (sequence?['value'] as num?)?.toInt() ?? 0,
      });
    });
  }

  /// Arabic documentation: يعيد الإحصاء اليومي بعد تطبيق خطوط التصفير.
  Future<Map<String, int>> readDailyHistory({int days = 30}) async {
    final db = await _databaseProvider();
    final rows = await _events.find(db);
    final result = <String, int>{};
    final baselines = <String, int>{};
    for (final row in rows) {
      final day = row.value['date'] as String;
      final sequence = (row.value['sequence'] as num).toInt();
      final baseline = baselines[day] ??=
          (await _meta.record('total:$day').get(db))?['sequence'] as int? ?? 0;
      if (sequence > baseline) {
        result[day] = (result[day] ?? 0) + 1;
      }
    }
    final sorted = result.keys.toList()..sort();
    return {
      for (final key in sorted.skip(
        sorted.length > days ? sorted.length - days : 0,
      ))
        key: result[key]!,
    };
  }

  /// Arabic documentation: يحفظ هدفاً شخصياً اختيارياً دون نسبته للدين.
  Future<int?> readTarget() async {
    final db = await _databaseProvider();
    return (await _meta.record('personal_target').get(db))?['value'] as int?;
  }

  Future<bool> readHapticsEnabled() async {
    final db = await _databaseProvider();
    return (await _meta.record('haptics_enabled').get(db))?['value'] == true;
  }

  Future<void> writeHapticsEnabled(bool enabled) async {
    final db = await _databaseProvider();
    await _meta.record('haptics_enabled').put(db, {'value': enabled});
  }

  /// Arabic documentation: يحدّث الهدف الشخصي أو يمسحه عند تمرير قيمة فارغة.
  Future<void> writeTarget(int? value) async {
    if (value != null && value <= 0) {
      throw ArgumentError.value(
        value,
        'value',
        'A personal target must be positive.',
      );
    }
    final db = await _databaseProvider();
    if (value == null) {
      await _meta.record('personal_target').delete(db);
    } else {
      await _meta.record('personal_target').put(db, {'value': value});
    }
  }
}

/// النصوص المعتمدة للعداد ولقطات الشاشة الرئيسية.
const tasbeehChoices = [3, 7, 10, 33, 50, 100];
const requiredDhikr = [
  'subhan_allah',
  'alhamdulillah',
  'allahu_akbar',
  'salawat',
];
const electronicDhikr = <(String, String)>[
  ('subhan_allah', 'سُبْحَانَ اللَّهِ'),
  ('alhamdulillah', 'الْحَمْدُ لِلَّهِ'),
  ('allahu_akbar', 'اللَّهُ أَكْبَرُ'),
  (
    'salawat',
    'اللَّهُمَّ صَلِّ عَلَى نَبِيِّنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ وَسَلِّمْ تَسْلِيمًا كَثِيرًا',
  ),
  ('astaghfirullah', 'أَسْتَغْفِرُ اللَّهَ'),
  ('tahlil', 'لَا إِلَهَ إِلَّا اللَّهُ'),
  ('subhan_bihamdih', 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'),
  ('subhan_azim', 'سُبْحَانَ اللَّهِ الْعَظِيمِ'),
  ('hawqala', 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ'),
];

// Short passages from the bundled Hisn al-Muslim. Never part of the four quotas.
const optionalDhikr = <(String, String)>[
  ('hisn-27-96', 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ'),
  ('hisn-27-98', 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبَيِّنَا مُحَمَّدٍ'),
  ('hisn-130-259', 'سُبْحَانَ اللَّهِ الْعَظِيمِ وَبِحَمْدِهِ'),
  (
    'hisn-130-256',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحانَ اللَّهِ الْعَظِيمِ',
  ),
  (
    'hisn-27-94',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ: عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ',
  ),
];
const allDhikr = [...electronicDhikr, ...optionalDhikr];
