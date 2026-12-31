import 'mushaf_paragraph.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_palette.dart';
import '../../../core/design/companion.dart';
import '../../home_widget/data/widget_snapshot_refresh.dart';
import '../data/quran_dataset_repository.dart';
import '../data/quran_program_store.dart';
import '../domain/quran_dataset.dart';

final quranProgramStoreProvider = Provider<QuranProgramStore>(
  (ref) => QuranProgramStore(),
);

/// Arabic documentation: جلسة قراءة اختيارية بعد الصلاة تتقدم بتأكيد صريح.
class QuranProgramPage extends ConsumerStatefulWidget {
  const QuranProgramPage({super.key, this.initialPrayer});
  final String? initialPrayer;

  @override
  ConsumerState<QuranProgramPage> createState() => _QuranProgramPageState();
}

class _QuranProgramPageState extends ConsumerState<QuranProgramPage> {
  static const _prayers = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
    'morning',
    'evening',
  ];
  static const _prayerLabels = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
    'morning': 'ورد الصباح',
    'evening': 'ورد المساء',
  };
  QuranDataset? _dataset;
  Map<String, Object?>? _session;
  String _prayer = 'fajr';
  int _amount = 5;
  int _cursor = 0;
  List<Map<String, Object?>> _history = const [];
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    if (_prayerLabels.containsKey(widget.initialPrayer)) {
      _prayer = widget.initialPrayer!;
    }
    _load();
  }

  /// Arabic documentation: يحمّل النص دون اتصال ويفتح جلسة اليوم.
  Future<void> _load() async {
    final dataset = await QuranDatasetRepository().dataset();
    final store = ref.read(quranProgramStoreProvider);
    final cursor = await store.readCursor();
    _amount = await store.readAmount();
    final fullAmount = await store.readAmount(full: true);
    final session = await store.openSession(
      localDate: DateTime.now(),
      prayerId: _prayer,
      amount: _isFull(_prayer) ? fullAmount : _amount,
      totalAyahs: dataset.ayahCount,
      lengths: dataset.surahs.map((s) => s.ayahCount),
    );
    final history = await store.readCompletedSessions(limit: 10);
    await store.publishNextPortion();
    if (!mounted) return;
    setState(() {
      _dataset = dataset;
      _cursor = cursor;
      _prayer = session['prayer'] as String;
      _session = session;
      _history = history;
      _busy = false;
    });
  }

  /// Arabic documentation: يفتح جلسة مستقلة لمعرّف الصلاة والتاريخ المحلي.
  Future<void> _selectPrayer(String? value) async {
    if (value == null) return;
    setState(() {
      _prayer = value;
      _busy = true;
    });
    await _load();
  }

  bool _isFull(String id) => id == 'morning' || id == 'evening';

  /// Arabic documentation: يحسب موضعاً مسطحاً ويعيد رقم السورة والآية.
  (int, int) _locate(int index) {
    var remaining = index;
    for (final surah in _dataset!.surahs) {
      if (remaining < surah.ayahCount) return (surah.number, remaining + 1);
      remaining -= surah.ayahCount;
    }
    final last = _dataset!.surahs.last;
    return (last.number, last.ayahCount);
  }

  @override
  Widget build(BuildContext context) {
    if (_busy || _dataset == null || _session == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final start = (_session!['start_index'] as num).toInt();
    final end = (_session!['end_index'] as num).toInt();
    final complete = _session!['completed'] == true;
    final verses = <({int surah, int ayah, String text})>[];
    for (var index = start; index < end; index++) {
      final location = _locate(index);
      verses.add((
        surah: location.$1,
        ayah: location.$2,
        text: _dataset!.verseBody(location.$1, location.$2)!,
      ));
    }
    final first = verses.isEmpty
        ? _locate(start)
        : (verses.first.surah, verses.first.ayah);
    final last = verses.isEmpty ? first : (verses.last.surah, verses.last.ayah);
    final remainingAyahs = (_dataset!.ayahCount - _cursor).clamp(
      0,
      _dataset!.ayahCount,
    );
    final estimatedDays = remainingAyahs == 0
        ? 0
        : (remainingAyahs / (_amount * 5)).ceil();
    return ListView(
      padding: const EdgeInsets.all(AppPalette.spaceMd),
      children: [
        Text(
          _isFull(_prayer) ? _prayerLabels[_prayer]! : 'ورد القرآن بعد الصلاة',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        const Text('برنامج قراءة شخصي اختياري. لا يُعرض كحكم أو سنة مخصوصة.'),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _prayer,
          decoration: const InputDecoration(labelText: 'جلسة الصلاة'),
          items: [
            for (final prayer in _prayers)
              DropdownMenuItem(
                value: prayer,
                child: Text(_prayerLabels[prayer]!),
              ),
          ],
          onChanged: _selectPrayer,
        ),
        const SizedBox(height: 12),
        if (!_isFull(_prayer))
          DropdownButtonFormField<int>(
            initialValue: _amount,
            decoration: const InputDecoration(
              labelText: 'عدد الآيات للجلسة الجديدة',
            ),
            items: [
              for (var amount = 5; amount <= 10; amount++)
                DropdownMenuItem(value: amount, child: Text('$amount آيات')),
            ],
            onChanged: (value) async {
              if (value == null) return;
              final store = ref.read(quranProgramStoreProvider);
              await store.saveAmount(value);
              await store.publishNextPortion();
              if (mounted) setState(() => _amount = value);
            },
          ),
        Card(
          child: ListTile(
            title: Text(
              '${_dataset!.surah(first.$1)!.name} ${first.$2} — ${_dataset!.surah(last.$1)!.name} ${last.$2}',
              textDirection: TextDirection.rtl,
            ),
            subtitle: Text(
              'موضع البرنامج: ${(_cursor / _dataset!.ayahCount * 100).floor()}%',
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: const Text('مدة القراءة التقديرية'),
            subtitle: Text(
              estimatedDays == 0
                  ? 'اكتملت الدورة الحالية.'
                  : 'حوالي $estimatedDays يومًا عند إتمام خمس جلسات يوميًا، في كل جلسة $_amount آيات.',
            ),
          ),
        ),
        if (_history.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'آخر الجلسات المكتملة',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final item in _history)
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text('${_prayerLabels[item['prayer']]} · ${item['date']}'),
              subtitle: Text(
                'الآيات ${(item['start_index'] as num).toInt() + 1}–${item['end_index']}',
              ),
            ),
        ],
        if (verses.isEmpty)
          const Card(
            child: ListTile(
              title: Text(
                'اكتمل المصحف. يمكنك بدء دورة جديدة من الإعدادات لاحقاً.',
              ),
            ),
          ),
        if (_cursor >= _dataset!.ayahCount)
          FilledButton.tonal(
            onPressed: () async {
              await ref.read(quranProgramStoreProvider).startNewCycle();
              await _load();
            },
            child: const Text('بدء دورة جديدة من الفاتحة'),
          ),
        for (final number in verses.map((v) => v.surah).toSet()) ...[
          Text(
            _dataset!.surah(number)!.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (verses.any((v) => v.surah == number && v.ayah == 1) &&
              _dataset!.openingBasmala(number) != null)
            Text(
              _dataset!.openingBasmala(number)!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 24,
                height: 2,
              ),
            ),
          Panel(
            child: MushafParagraph(
              spans: [
                for (final v in verses.where((v) => v.surah == number)) ...[
                  TextSpan(text: v.text),
                  TextSpan(
                    text:
                        '\u202f\u200f\ufd3f${Companion.digits(v.ayah)}\ufd3e\u200f ',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 25,
                height: 2,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: complete || verses.isEmpty
              ? null
              : () async {
                  final sessionDate = DateTime.parse(
                    _session!['date'] as String,
                  );
                  final sessionPrayer = _session!['prayer'] as String;
                  final updater = ref.read(widgetSnapshotRefreshProvider);
                  final saved = await ref
                      .read(quranProgramStoreProvider)
                      .completeSession(
                        localDate: sessionDate,
                        prayerId: sessionPrayer,
                      );
                  if (saved) {
                    await updater.worshipChanged();
                    if (mounted) await _load();
                  }
                },
          icon: const Icon(Icons.check_circle_outline),
          label: Text(switch (_prayer) {
            'morning' => 'أكملت ورد الصباح',
            'evening' => 'أكملت ورد المساء',
            _ => 'أكملت ورد الصلاة',
          }),
        ),
      ],
    );
  }
}
