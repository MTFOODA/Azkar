import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_palette.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/design/companion.dart';
import '../data/electronic_tasbeeh_store.dart';
import '../../home_widget/data/widget_snapshot_refresh.dart';
import '../../worship/domain/daily_worship_progress.dart';

/// Arabic documentation: واجهة تسبيح إلكتروني محلية بعدادات مستقلة لكل ذكر.
class ElectronicTasbeehPage extends ConsumerStatefulWidget {
  const ElectronicTasbeehPage({super.key});

  @override
  ConsumerState<ElectronicTasbeehPage> createState() =>
      _ElectronicTasbeehPageState();
}

class _ElectronicTasbeehPageState extends ConsumerState<ElectronicTasbeehPage>
    with WidgetsBindingObserver {
  List<(String, String)> _dhikr = electronicDhikr;
  final _pages = PageController(viewportFraction: .9);
  late final ElectronicTasbeehStore _store;
  String? _prayer;
  String? _window;
  Map<String, int> _session = {};
  bool _finished = false;
  bool get _tracking =>
      _prayer != null && !_finished && _index < requiredDhikr.length;
  int get _display => _tracking
      ? (_session[_dhikr[_index].$1] ?? 0).clamp(0, _round)
      : _count % _round;
  int? get _remaining {
    for (var i = 0; i < requiredDhikr.length; i++) {
      final id = requiredDhikr[i];
      if ((_session[id] ?? 0) < (_targets[id] ?? 33)) return i;
    }
    return null;
  }

  DateTime _day = DateTime.now();
  int _index = 0;
  int _count = 0;
  Map<String, int> _targets = {};
  int get _round => _targets[_dhikr[_index].$1] ?? 33;
  int get _next => (_index + 1) % _dhikr.length;
  int _revision = 0;
  int _total = 0;
  int? _target;
  Map<String, int> _history = {};
  bool _ready = false;
  bool _haptics = false;
  Future<void> _queue = Future<void>.value();
  Timer? _midnightCheck;

  @override
  void initState() {
    super.initState();
    _store = ElectronicTasbeehStore(owner: ref.read(localUserIdProvider));
    WidgetsBinding.instance.addObserver(this);
    _drainWidgetActions();
    _midnightCheck = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = DateTime.now();
      if (now.year != _day.year ||
          now.month != _day.month ||
          now.day != _day.day) {
        _day = now;
        _drainWidgetActions();
      } else {
        _store.currentWindow().then((next) {
          if (mounted && next != _window) _drainWidgetActions();
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightCheck?.cancel();
    _pages.dispose();
    super.dispose();
  }

  /// يقرأ النقرات الجديدة عند الرجوع من المشغّل.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _drainWidgetActions();
  }

  /// Arabic documentation: يعيد الأعداد اليومية والهدف والتاريخ المحلي.
  Future<void> _refresh({List<(int, int)>? latest}) async {
    final revision = ++_revision;
    final values = await Future.wait<Object?>([
      latest == null ? _store.snapshotCounts(_day) : Future.value(latest),
      _store.readTarget(),
      latest == null
          ? _store.readDailyHistory(days: 30)
          : Future.value(<String, int>{
              ..._history,
              _day.toIso8601String().substring(0, 10): latest.first.$2,
            }),
      _store.readHapticsEnabled(),
      _store.roundTargets(),
      _store.sessionDetails(_day),
    ]);
    if (!mounted || revision != _revision) return;
    final all = values[0] as List<(int, int)>;
    if (_index >= all.length || _dhikr.length != all.length) return;
    final counts = all[_index];
    setState(() {
      _count = counts.$1;
      _total = counts.$2;
      _target = values[1] as int?;
      _history = values[2] as Map<String, int>;
      _haptics = values[3] as bool;
      _targets = values[4] as Map<String, int>;
      final details = values[5] as Map<String, Object?>;
      _window = details['window'] as String?;
      _prayer = details['prayer'] as String?;
      _session =
          (details['sessions'] as Map<String, Map<String, int>>)[_prayer] ?? {};
      _finished = (details['finished'] as List).contains(_prayer);
      _ready = true;
    });
    try {
      final bridge = ref.read(nativeWidgetBridgeProvider);
      if (!bridge.isSupported) return;

      if (!mounted || revision != _revision) return;
      await ref
          .read(nativeWidgetBridgeProvider)
          .updateSnapshot(
            key: 'tasbeeh',
            details: {
              ...values[5] as Map<String, Object?>,
              'total': _total,
              'targets': _targets,
              'order': [for (final d in _dhikr) d.$1],
              'date':
                  '${_day.year}${_day.month.toString().padLeft(2, "0")}${_day.day.toString().padLeft(2, "0")}',
              'labels': {for (final d in _dhikr) d.$1: d.$2},
              for (var i = 0; i < _dhikr.length; i++) _dhikr[i].$1: all[i].$1,
            },
            title: 'المسبحة الإلكترونية',
            primary: _dhikr[_index].$2,
            secondary: 'الذكر $_count · مجموع اليوم $_total',
            route: '/tasbeeh',
            namespace: ref.read(localUserIdProvider),
            dhikrId: _dhikr[_index].$1,
          );
    } on Object {
      // Local counter interactions do not depend on launcher availability.
    }
  }

  /// Arabic documentation: يطبق طابور النقرات الأصلي بمعرّفات تمنع التكرار.
  Future<void> _drainWidgetActions() async {
    try {
      await ref.read(widgetSnapshotRefreshProvider).refresh('tasbeeh');
    } on Object {
      // Keep native commands queued if local storage or the bridge fails.
    }
    _day = DateTime.now();
    final window = await _store.currentWindow();
    final prayer = await _store.chosenPrayer(_day, window);
    final active = await _store.activeDhikr();
    var selected = await _store.selectedIndex();
    if (!mounted) return;
    _dhikr = active;
    if (_index >= active.length) _index = 0;
    if (selected >= active.length) selected = 0;
    if (prayer != null && !await _store.sessionComplete(_day, prayer)) {
      final counts = (await _store.sessions(_day))[prayer]!;
      final targets = await _store.roundTargets();
      final first = requiredDhikr.indexWhere(
        (id) => counts[id]! < targets[id]!,
      );
      if (first >= 0) selected = first;
    }
    await _store.select(_dhikr[selected].$1);
    if (mounted) {
      _index = selected;
      if (_pages.hasClients) {
        _pages.jumpToPage(selected);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pages.hasClients) _pages.jumpToPage(_index);
        });
      }
      await _refresh();
    }
  }

  /// Arabic documentation: يسلسل الزيادات ويمنع فقد النقرات السريعة.
  void _increment() {
    final updater = ref.read(widgetSnapshotRefreshProvider);
    _queue = _queue.catchError((Object _) {}).then((_) async {
      final id = _dhikr[_index].$1;
      final now = DateTime.now();
      _day = DateTime(now.year, now.month, now.day);
      final currentWindow = await _store.currentWindow();
      final prayer = await _store.chosenPrayer(now, currentWindow);
      final done = await _store.increment(now, id, prayer: prayer);
      if (done) await updater.worshipChanged();
      if (!mounted) return;
      final latest = await _store.snapshotCounts(_day);
      final count = latest[_dhikr.indexWhere((d) => d.$1 == id)].$1;
      if (!mounted) return;
      var next = _index;
      if (id == _dhikr[_index].$1) {
        if (done) {
          next = requiredDhikr.length;
        } else if (prayer != null &&
            requiredDhikr.contains(id) &&
            !await _store.sessionComplete(now, prayer)) {
          _session = (await _store.sessions(now))[prayer]!;
          if (_session[id]! >= _round) next = _remaining ?? _next;
        } else if (count % _round == 0) {
          next = _next;
        }
      }
      if (next != _index) {
        _index = next;
        await _store.select(_dhikr[_index].$1);
        if (mounted && _pages.hasClients) _pages.jumpToPage(_index);
      }
      if (!mounted) return;
      if (_haptics) await HapticFeedback.selectionClick();
      await _refresh(latest: latest);
    });
  }

  Future<void> _configureExtras() async {
    final chosen = _dhikr.map((item) => item.$1).toSet();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('أذكار إضافية من حصن المسلم'),
        scrollable: true,
        content: StatefulBuilder(
          builder: (context, update) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'اختياراتك تظهر بعد أذكار الصلاة، ولا تدخل في حساب إتمامها.',
              ),
              for (final d in optionalDhikr)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.$2),
                  value: chosen.contains(d.$1),
                  onChanged: (value) => update(() {
                    if (value == true) {
                      chosen.add(d.$1);
                    } else {
                      chosen.remove(d.$1);
                    }
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    await _queue;
    await _store.setExtras(chosen);
    if (mounted) await _drainWidgetActions();
  }

  Future<void> _configureRounds() async {
    final values = {..._targets};
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('عدد التكرارات لكل ذكر'),
        content: SizedBox(
          width: 390,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final d in _dhikr) ...[
                  if (d == _dhikr.first || d == _dhikr[requiredDhikr.length])
                    Text(
                      d == _dhikr.first ? 'أذكار جلسة الصلاة' : 'أذكار إضافية',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(child: Text(d.$2)),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 86,
                          child: DropdownButtonFormField<int>(
                            initialValue: values[d.$1] ?? 33,
                            isExpanded: true,
                            items: [
                              for (final n in tasbeehChoices)
                                DropdownMenuItem(
                                  value: n,
                                  child: Text(Companion.digits(n)),
                                ),
                            ],
                            onChanged: (n) {
                              if (n != null) values[d.$1] = n;
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    await _store.saveRoundTargets(values);
    if (mounted) await _refresh();
  }

  void _goToDhikr(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: Companion.duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _resetDhikr() async {
    if (!await _confirm(
      'تصفير الذكر الحالي',
      'سيبدأ عداد هذا الذكر من الصفر، وستبقى السجلات التاريخية محفوظة.',
    )) {
      return;
    }
    await _store.resetDhikr(_day, _dhikr[_index].$1, prayer: _prayer);
    await _refresh();
  }

  Future<void> _resetTotal() async {
    if (!await _confirm(
      'تصفير مجموع اليوم',
      'سيبدأ مجموع اليوم من الصفر، وستبقى سجلات الزيادات محفوظة.',
    )) {
      return;
    }
    await _store.resetDailyTotal(_day);
    await _refresh();
  }

  Future<void> _setTarget() async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('هدف شخصي اختياري'),
        children: [
          for (final n in tasbeehChoices)
            RadioMenuButton<int>(
              value: n,
              groupValue: _target,
              onChanged: (n) => Navigator.pop(context, n),
              child: Text(Companion.digits(n)),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, -1),
            child: const Text('مسح الهدف'),
          ),
        ],
      ),
    );
    if (result == null) return;
    await _store.writeTarget(result < 0 ? null : result);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(AppPalette.spaceMd),
            children: [
              const CompanionHeading(
                'المسبحة',
                'عدّاد هادئ للتسبيح والذكر',
                Icons.touch_app_outlined,
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey(_prayer),
                        isExpanded: true,
                        initialValue: _prayer ?? 'auto',
                        decoration: const InputDecoration(
                          labelText: 'جلسة التسبيح',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'auto',
                            child: Text('تلقائي حسب مواقيت الصلاة'),
                          ),
                          for (final p in WorshipGoals.prayers.entries)
                            DropdownMenuItem(
                              value: p.key,
                              child: Text('بعد صلاة ${p.value}'),
                            ),
                        ],
                        onChanged: (id) async {
                          await _queue;
                          await _store.choosePrayer(
                            DateTime.now(),
                            id == 'auto' ? null : id,
                            await _store.currentWindow(),
                          );
                          if (mounted) await _drainWidgetActions();
                        },
                      ),
                      const SizedBox(height: 8),
                      if (_prayer != null) ...[
                        Row(
                          children: [
                            for (final id in requiredDhikr)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 4,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: _finished
                                        ? 1
                                        : ((_session[id] ?? 0) /
                                                  (_targets[id] ?? 33))
                                              .clamp(0.0, 1.0),
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        _prayer == null
                            ? 'اختر الصلاة لربط التسبيح بمتابعتك'
                            : _finished
                            ? 'أتممت تسبيح ${WorshipGoals.prayers[_prayer]} • ما بعده إضافي'
                            : _tracking
                            ? 'الأذكار الأساسية • ${Companion.digits(_index + 1)} من ٤'
                            : 'ذكر إضافي خارج جلسة الصلاة',
                        style: theme.textTheme.labelLarge,
                      ),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'اسحب لتغيير الذكر واضغط على العدّاد للتسبيح',
                            ),
                          ),
                          IconButton(
                            tooltip: 'إضافة ذكر من المكتبة',
                            icon: const Icon(Icons.playlist_add_rounded),
                            onPressed: _ready ? _configureExtras : null,
                          ),
                          IconButton(
                            tooltip: 'عدد التكرارات لكل ذكر',
                            icon: const Icon(Icons.tune_rounded),
                            onPressed: _ready ? _configureRounds : null,
                          ),
                          IconButton(
                            tooltip: 'الاهتزاز',
                            icon: Icon(
                              _haptics
                                  ? Icons.vibration
                                  : Icons.vibration_outlined,
                            ),
                            onPressed: () async {
                              final next = !_haptics;
                              setState(() => _haptics = next);
                              await _store.writeHapticsEnabled(next);
                            },
                          ),
                        ],
                      ),
                      SizedBox(
                        height: 118,
                        child: PageView.builder(
                          scrollBehavior: ScrollConfiguration.of(context)
                              .copyWith(
                                dragDevices: {
                                  ...ScrollConfiguration.of(context)
                                      .dragDevices,
                                  PointerDeviceKind.mouse,
                                },
                              ),
                          controller: _pages,
                          itemCount: _dhikr.length,
                          onPageChanged: (index) async {
                            setState(() {
                              _index = index;
                            });
                            await _store.select(_dhikr[index].$1);
                            if (mounted) await _refresh();
                          },
                          itemBuilder: (context, index) => Card(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Text(
                                  _dhikr[index].$2,
                                  textAlign: TextAlign.center,
                                  textDirection: TextDirection.rtl,
                                  style:
                                      (_dhikr[index].$2.length > 45
                                              ? theme.textTheme.titleMedium
                                              : theme.textTheme.titleLarge)
                                          ?.copyWith(fontFamily: 'Amiri'),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'الذكر السابق',
                            onPressed: _index == 0
                                ? null
                                : () => _goToDhikr(_index - 1),
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 17,
                            ),
                          ),
                          Text(
                            Companion.digits(
                              '${_index + 1} من ${_dhikr.length}',
                            ),
                          ),
                          IconButton(
                            tooltip: 'الذكر التالي',
                            onPressed: _index + 1 == _dhikr.length
                                ? null
                                : () => _goToDhikr(_index + 1),
                            icon: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 17,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 270),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: CustomPaint(
                            painter: _Beads(
                              theme.colorScheme,
                              _display,
                              _round,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Material(
                                color: theme.colorScheme.secondaryContainer,
                                shape: const CircleBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _increment,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      FittedBox(
                                        child: AnimatedSwitcher(
                                          duration: Companion.motion(
                                            context,
                                            Companion.micro,
                                          ),
                                          transitionBuilder:
                                              (child, animation) =>
                                                  ScaleTransition(
                                                    scale:
                                                        Tween<double>(
                                                          begin: .82,
                                                          end: 1,
                                                        ).animate(
                                                          CurvedAnimation(
                                                            parent: animation,
                                                            curve: Curves
                                                                .easeOutCubic,
                                                          ),
                                                        ),
                                                    child: FadeTransition(
                                                      opacity: animation,
                                                      child: child,
                                                    ),
                                                  ),
                                          child: Text(
                                            Companion.digits(_display),
                                            key: ValueKey(_count),
                                            style: theme.textTheme.displayMedium
                                                ?.copyWith(
                                                  color:
                                                      theme.colorScheme.primary,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ),
                                      ),
                                      Text('من ${Companion.digits(_round)}'),
                                      if (_target != null)
                                        Text(
                                          'الهدف اليومي ${Companion.digits(_target!)}',
                                        ),
                                      const Icon(Icons.add),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        'التالي · ${_dhikr[_next].$2} × ${Companion.digits(_targets[_dhikr[_next].$1] ?? 33)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        'إجمالي هذا الذكر اليوم ${Companion.digits(_count)}',
                      ),
                      Center(
                        child: TextButton.icon(
                          onPressed: _resetDhikr,
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('تصفير الذكر الحالي'),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text('مجموع اليوم', style: theme.textTheme.titleMedium),
                      AnimatedSwitcher(
                        duration: Companion.motion(context, Companion.micro),
                        child: Text(
                          '$_total',
                          key: ValueKey(_total),
                          style: theme.textTheme.displayMedium,
                        ),
                      ),
                      if (_target case final target?) ...[
                        LinearProgressIndicator(
                          value: (_total / target).clamp(0, 1),
                        ),
                        Text('هدف شخصي: $target'),
                      ],
                      TextButton(
                        onPressed: _setTarget,
                        child: Text(
                          _target == null
                              ? 'إضافة هدف شخصي اختياري'
                              : 'تغيير الهدف الشخصي',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _resetTotal,
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('تصفير مجموع اليوم'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('إحصاءات آخر الأيام', style: theme.textTheme.titleMedium),
              for (final item in _history.entries.toList().reversed.take(7))
                ListTile(
                  dense: true,
                  title: Text(item.key),
                  trailing: Text('${item.value}'),
                ),
              const Text(
                'الأذكار معروضة دون أعداد مخصوصة أو وعود بفضل غير موثق.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Beads extends CustomPainter {
  const _Beads(this.colors, this.count, this.target);
  final int target;
  final ColorScheme colors;
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 7;
    final pen = Paint();
    final steps = target.clamp(1, 60);
    for (var i = 0; i < steps; i++) {
      final theta = 2 * math.pi * i / steps - math.pi / 2;
      pen.color = i < (count * steps / target).round()
          ? colors.primary
          : colors.outline;
      canvas.drawCircle(center + Offset.fromDirection(theta, radius), 4, pen);
    }
  }

  @override
  bool shouldRepaint(_Beads oldDelegate) =>
      oldDelegate.target != target ||
      oldDelegate.count != count ||
      oldDelegate.colors != colors;
}
