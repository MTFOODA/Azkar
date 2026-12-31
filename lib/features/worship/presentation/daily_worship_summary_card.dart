import 'package:go_router/go_router.dart';

import '../../home_widget/data/widget_snapshot_refresh.dart';

import '../../../core/design/companion.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../core/design/app_palette.dart';
import '../../../core/providers/app_providers.dart';
import '../../prayer_tracking/domain/prayer_completion_state_machine.dart';
import '../data/daily_worship_store.dart';
import '../domain/daily_worship_progress.dart';

final dailyWorshipStoreProvider = Provider<DailyWorshipStore>(
  (ref) => DailyWorshipStore(),
);

/// Arabic documentation: يعرض أهداف الصلاة والقرآن وإحصاءات العادة الشخصية.
class DailyWorshipSummaryCard extends ConsumerStatefulWidget {
  const DailyWorshipSummaryCard({
    required this.userId,
    required this.today,
    required this.prayerStates,
    this.showDetails = true,
    super.key,
  });

  final bool showDetails;
  final String userId;
  final DateTime today;
  final List<PrayerCompletionState> prayerStates;

  @override
  ConsumerState<DailyWorshipSummaryCard> createState() =>
      _DailyWorshipSummaryCardState();
}

class _DailyWorshipSummaryCardState
    extends ConsumerState<DailyWorshipSummaryCard> {
  late DateTime _selected = DateTime(
    widget.today.year,
    widget.today.month,
    widget.today.day,
  );

  Map<String, Map<String, Map<String, Object?>>> _history = {};
  List<PrayerCompletionState> _prayerHistory = const [];
  final _summaryKey = GlobalKey();
  int _loadRevision = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DailyWorshipSummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.today != widget.today || oldWidget.userId != widget.userId) {
      _selected = DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day,
      );
      _load();
    } else if (oldWidget.prayerStates != widget.prayerStates) {
      _load();
    }
  }

  /// Arabic documentation: يجمع السجلات المحلية ولا يرسلها إلى خدمات خارجية.
  Future<void> _load() async {
    final revision = ++_loadRevision;
    final local = ref.read(dailyWorshipStoreProvider);
    final data = await Future.wait<Object>([
      local.readAllDays(),
      ref
          .read(localPrayerCompletionStoreProvider)
          .occurrencesForAccount(userId: widget.userId),
    ]);
    if (!mounted || revision != _loadRevision) return;
    setState(() {
      _history = data[0] as Map<String, Map<String, Map<String, Object?>>>;
      _prayerHistory = data[1] as List<PrayerCompletionState>;
      _loading = false;
    });
    await _syncToday();
  }

  /// تشترك البطاقة والودجت في استبعاد الأهداف غير المنطبقة حتى عند تصفح الأيام الماضية.
  Future<void> _syncToday() async {
    final p = _progress(widget.today);
    try {
      await ref
          .read(nativeWidgetBridgeProvider)
          .updateSnapshot(
            key: 'worship',
            title: 'متابعة العبادة اليومية',
            primary: p.percent == null
                ? 'لا أهداف منطبقة'
                : '${p.completedCount} من ${p.applicableCount} أهداف · ${p.percent}٪',
            secondary: p.breakdown,
            route: '/worship',
            details: {
              'date': _key(widget.today).replaceAll('-', ''),
              'marks': p.marks.map((k, v) => MapEntry(k, v.name)),
            },
            namespace: widget.userId,
            progress: (p.percent ?? 0) / 100,
          );
    } on Object catch (error) {
      debugPrint('Widget update failed: $error');
    }
  }

  String _key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  DailyWorshipProgress _progress(DateTime date) {
    return DailyWorshipProgress.forDay(
      date,
      _history[_key(date)] ?? const {},
      _prayerHistory,
    );
  }

  Future<void> _toggle(String id, DailyGoalMark mark) async {
    if (mark == DailyGoalMark.notApplicable) {
      await _setNA(id, false);
      return;
    }
    final complete = mark != DailyGoalMark.completed;
    if (!WorshipGoals.prayers.containsKey(id)) {
      await _setGoal(id, complete);
      return;
    }
    try {
      final ok = await ref
          .read(widgetSnapshotRefreshProvider)
          .setPrayer(widget.userId, id, _selected, complete);
      if (!mounted) return;
      if (ok) {
        await _load();
        return;
      }
    } catch (_) {
      // A prayer requires a real occurrence and its time zone.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر تسجيل الصلاة. تحقق من الموقع ومواقيت الصلاة.'),
        ),
      );
    }
  }

  Future<void> _setGoal(String id, bool value) async {
    await ref
        .read(dailyWorshipStoreProvider)
        .setCompleted(_selected, id, value);
    if (mounted) await _load();
  }

  Future<void> _setNA(String id, bool value) async {
    await ref
        .read(dailyWorshipStoreProvider)
        .setNotApplicable(_selected, id, value);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    final progress = _progress(_selected);
    if (!widget.showDetails) {
      return ListTile(
        leading: const Icon(Icons.checklist_rounded),
        title: const Text('متابعة العبادة اليومية'),
        trailing: Text(
          '${progress.completedCount}/${progress.applicableCount}',
        ),
        onTap: () => context.push('/worship'),
      );
    }
    final today = DateTime(
      widget.today.year,
      widget.today.month,
      widget.today.day,
    );
    final week = [
      for (var offset = 6; offset >= 0; offset--)
        _progress(DateTime(today.year, today.month, today.day - offset)),
    ];
    final month = [
      for (var offset = 29; offset >= 0; offset--)
        _progress(DateTime(today.year, today.month, today.day - offset)),
    ];
    int? average(List<DailyWorshipProgress> days) {
      final values = days
          .where((day) => day.hasRecord && day.percent != null)
          .map((day) => day.percent!)
          .toList();
      if (values.isEmpty) return null;
      return (values.reduce((a, b) => a + b) / values.length).round();
    }

    var streak = 0;
    for (var offset = 0; offset < 90; offset++) {
      final day = _progress(
        DateTime(today.year, today.month, today.day - offset),
      );
      if (!day.hasRecord || day.completedCount == 0) break;
      streak++;
    }
    final colors = Theme.of(context).colorScheme;
    final canEdit = !_selected.isAfter(today);
    Widget panel(String id, List<Widget> items) => Card(
      key: id == 'prayers' ? _summaryKey : ValueKey('worship-$id'),
      child: Padding(
        padding: const EdgeInsets.all(AppPalette.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    );
    Widget target(String id, String label, Color color) {
      final mark = progress.marks[id]!;
      final checked = mark == DailyGoalMark.completed;
      final excluded = mark == DailyGoalMark.notApplicable;
      return Semantics(
        label: label,
        checked: checked,
        hint: excluded
            ? 'غير منطبق، اضغط لاستعادة الهدف'
            : 'اضغط مطوّلًا لاستثناء الهدف',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: excluded
                ? colors.surfaceContainerHighest
                : checked
                ? color
                : color.withValues(alpha: .09),
            borderRadius: BorderRadius.circular(13),
            clipBehavior: Clip.antiAlias,
            animationDuration: Companion.motion(context, Companion.micro),
            child: InkWell(
              key: ValueKey('goal-$id'),
              onTap: canEdit ? () => _toggle(id, mark) : null,
              onLongPress: canEdit ? () => _setNA(id, !excluded) : null,
              child: SizedBox(
                height: 44,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: Companion.motion(context, Companion.micro),
                    child: Icon(
                      excluded
                          ? Icons.remove_rounded
                          : checked
                          ? Icons.check_rounded
                          : Icons.radio_button_unchecked_rounded,
                      key: ValueKey(mark),
                      size: checked ? 26 : 18,
                      color: excluded
                          ? colors.onSurfaceVariant
                          : checked
                          ? ThemeData.estimateBrightnessForColor(color) ==
                                    Brightness.dark
                                ? Colors.white
                                : Colors.black87
                          : color,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final reading = WorshipGoals.dailyReading(_selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        panel('prayers', [
          Row(
            children: [
              Expanded(
                child: Text(
                  'متابعة العبادة اليومية',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: canEdit
                    ? () {
                        setState(
                          () => _selected = DateTime(
                            _selected.year,
                            _selected.month,
                            _selected.day - 1,
                          ),
                        );
                        _load();
                      }
                    : null,
                icon: const Icon(Icons.chevron_left),
                tooltip: 'اليوم السابق',
              ),
              Text(DateFormat.Md('ar').format(_selected)),
              IconButton(
                onPressed: _key(_selected) == _key(today)
                    ? null
                    : () {
                        setState(
                          () => _selected = DateTime(
                            _selected.year,
                            _selected.month,
                            _selected.day + 1,
                          ),
                        );
                        _load();
                      },
                icon: const Icon(Icons.chevron_right),
                tooltip: 'اليوم التالي',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (progress.percent ?? 0) / 100),
                  duration: Companion.motion(
                    context,
                    const Duration(milliseconds: 500),
                  ),
                  builder: (context, value, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(value: value, strokeWidth: 8),
                      Text(
                        progress.percent == null
                            ? '—'
                            : '${Companion.digits((value * 100).round())}٪',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  progress.percent == null
                      ? 'لا توجد أهداف منطبقة لهذا اليوم'
                      : 'أتممت ${Companion.digits(progress.completedCount)} من ${Companion.digits(progress.applicableCount)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                const Expanded(child: SizedBox()),
                for (final title in ['الصلاة', 'التسبيح', 'الورد'])
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
              ],
            ),
          ),
          for (final entry in WorshipGoals.prayers.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Expanded(
                    child: Text(
                      entry.value,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Expanded(
                    child: target(
                      entry.key,
                      'صلاة ${entry.value}',
                      colors.primary,
                    ),
                  ),
                  Expanded(
                    child: target(
                      '${entry.key}_tasbeeh',
                      'تسبيح ${entry.value}',
                      colors.secondary,
                    ),
                  ),
                  Expanded(
                    child: target(
                      '${entry.key}_quran',
                      'ورد ${entry.value}',
                      colors.tertiary,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'ورد كل صلاة من ٥ إلى ١٠ آيات. اضغط لتسجيل الإنجاز أو إلغائه، واضغط مطوّلًا لاستثناء هدف.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
        const SizedBox(height: 14),
        panel('quran', [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'القرآن الكريم',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: Text(DateFormat.MMMMd('ar').format(_selected)),
            leading: const Icon(Icons.menu_book_rounded),
            trailing: IconButton(
              tooltip: 'فتح المصحف',
              onPressed: () async {
                await context.push('/quran');
                if (mounted) await _load();
              },
              icon: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
            ),
          ),
          for (final entry in reading.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(switch (entry.key) {
                        'morning_quran' => Icons.wb_sunny_outlined,
                        'evening_quran' => Icons.nightlight_outlined,
                        _ => Icons.auto_awesome_rounded,
                      }, color: colors.primary),
                      title: Text(entry.value),
                      subtitle:
                          progress.marks[entry.key] ==
                              DailyGoalMark.notApplicable
                          ? const Text('غير منطبق')
                          : null,
                      onTap: () async {
                        await context.push(
                          entry.key == 'kahf_quran'
                              ? '/quran?surah=18'
                              : '/quran/program?prayer=${entry.key.split('_').first}',
                        );
                        if (mounted) await _load();
                      },
                    ),
                  ),
                  SizedBox(
                    width: 60,
                    child: target(entry.key, entry.value, colors.tertiary),
                  ),
                ],
              ),
            ),
          const Divider(),
          FilledButton.tonalIcon(
            onPressed: () async {
              await context.push('/quran/program');
              if (mounted) await _load();
            },
            icon: const Icon(Icons.bookmark_outline_rounded),
            label: const Text('قراءة ورد الصلاة'),
          ),
        ]),
        const SizedBox(height: 14),
        panel('calendar', [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(
              'تقويم النشاط',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: const Text('آخر ٣٠ يومًا · اضغط على يوم لعرض التفاصيل'),
          ),
          GridView.count(
            crossAxisCount: 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            mainAxisExtent: 46,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (int i = 0; i < 30; i++)
                Builder(
                  builder: (context) {
                    final date = DateTime(
                      today.year,
                      today.month,
                      today.day - 29 + i,
                    );
                    final day = month[i];
                    final active = DateUtils.isSameDay(_selected, date);
                    final percent = day.percent ?? 0;
                    final bg = day.hasRecord
                        ? Color.lerp(
                            colors.primaryContainer,
                            colors.primary,
                            percent / 100,
                          )!
                        : colors.surfaceContainerLow;
                    return Semantics(
                      selected: active,
                      label: DateFormat.MMMMd('ar').format(date),
                      child: Tooltip(
                        message: day.hasRecord ? '$percent٪' : 'بدون نشاط',
                        child: Material(
                          animationDuration: Companion.motion(
                            context,
                            Companion.micro,
                          ),
                          color: bg,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                            side: BorderSide(
                              color: active ? colors.onSurface : colors.outline,
                              width: active ? 2 : 1,
                            ),
                          ),
                          child: InkWell(
                            onTap: () => setState(() {
                              _selected = date;
                              final summary = _summaryKey.currentContext;
                              if (summary != null) {
                                Scrollable.ensureVisible(
                                  summary,
                                  duration: Companion.motion(
                                    context,
                                    const Duration(milliseconds: 330),
                                  ),
                                );
                              }
                            }),
                            child: Center(
                              child: Text(
                                Companion.digits(date.day),
                                style: TextStyle(
                                  color: percent >= 60
                                      ? colors.onPrimary
                                      : colors.onSurface,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final entry in [
                ('بدون نشاط', colors.surfaceContainerLow),
                ('جزئي', colors.primaryContainer),
                ('مكتمل', colors.primary),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.square_rounded, color: entry.$2, size: 15),
                    Text(' ${entry.$1}'),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                for (final row in [
                  [
                    ('التتابع الحالي', Companion.digits(streak)),
                    (
                      'أيام النشاط',
                      Companion.digits(
                        month.where((d) => d.completedCount > 0).length,
                      ),
                    ),
                  ],
                  [
                    (
                      'متوسط الأسبوع',
                      average(week) == null
                          ? '—'
                          : '${Companion.digits(average(week)!)}٪',
                    ),
                    (
                      'متوسط الشهر',
                      average(month) == null
                          ? '—'
                          : '${Companion.digits(average(month)!)}٪',
                    ),
                  ],
                ])
                  Row(
                    children: [
                      for (final e in row)
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                e.$2,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(e.$1, textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const Divider(),
          Text('آخر ٧ أيام', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var offset = 6; offset >= 0; offset--)
                Expanded(
                  child: _DayBar(
                    date: DateTime(today.year, today.month, today.day - offset),
                    progress: _progress(
                      DateTime(today.year, today.month, today.day - offset),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 8),
          Text(
            'تتبّع شخصي للعادات، وليس مقياساً للإيمان أو قبول العبادة.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
      ],
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({required this.date, required this.progress});
  final DateTime date;
  final DailyWorshipProgress progress;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        height: 46,
        alignment: Alignment.bottomCenter,
        child: Container(
          height: math.max(3, (progress.percent ?? 0) * .42),
          width: 18,
          decoration: BoxDecoration(
            color: progress.hasRecord
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      Text(
        DateFormat.E('ar').format(date),
        style: Theme.of(context).textTheme.labelSmall,
      ),
    ],
  );
}
