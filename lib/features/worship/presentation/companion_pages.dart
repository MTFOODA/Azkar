import 'dart:async';

import 'package:flutter/foundation.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/design/companion.dart';
import '../../../core/providers/app_providers.dart';
import '../../home/presentation/home_daily_worship_section.dart';
import '../../reminders/domain/reminder_preferences.dart';

/// قائمة موحدة من المكتبة المرفقة. لا يغير اسم البطاقة نص الدعاء.
class DevotionsPage extends ConsumerStatefulWidget {
  const DevotionsPage({super.key, this.memorial = false, this.group});
  final bool memorial;
  final String? group;
  @override
  ConsumerState<DevotionsPage> createState() => _DevotionsState();
}

class _DevotionsState extends ConsumerState<DevotionsPage> {
  late String group = widget.memorial
      ? 'للمتوفى'
      : switch (widget.group) {
          'morning' => 'الصباح',
          'evening' => 'المساء',
          'dua' => 'أدعية',
          _ => 'الكل',
        };
  bool reading = false;
  String name = '';
  final entries = <Map<String, dynamic>>[];
  final favorites = <String>{};
  final completed = <String>{};
  late final String namespace;
  late final SharedPreferences prefs;
  bool ready = false;
  String get today => DateTime.now().toIso8601String().substring(0, 10);
  @override
  void initState() {
    super.initState();
    namespace = ref.read(localUserIdProvider);
    _load();
  }

  /// يعيد التفضيلات المحلية لنفس المستخدم دون كتابة سجلات عن بُعد.
  Future<void> _load() async {
    prefs = await SharedPreferences.getInstance();
    favorites.addAll(prefs.getStringList('favorites.$namespace') ?? []);
    completed.addAll(prefs.getStringList('read.$namespace.$today') ?? []);
    for (final source in ['azkar', 'dua']) {
      final data = jsonDecode(
        await rootBundle.loadString(
          'assets/data/quick_content_library/$source.json',
        ),
      );
      entries.addAll((data['items'] as List).cast<Map<String, dynamic>>());
    }
    if (mounted) {
      setState(() {
        ready = true;
      });
    }
  }

  bool _matches(Map<String, dynamic> e) {
    final category = (e['categories'] as List).join(' ');
    if (widget.memorial &&
        !category.contains('للميت') &&
        !category.contains('دفن الميت')) {
      return false;
    }
    return switch (group) {
      'المفضلة' => favorites.contains(e['id']),
      'الصباح' || 'المساء' => category.contains(group),
      'النوم' => category.contains('النوم'),
      'بعد الصلاة' => category.contains('بعد السلام من الصلاة'),
      'أدعية' => e['type'] == 'dua',
      _ => true,
    };
  }

  void _toggle(Set<String> set, String key, String id) {
    setState(() {
      if (!set.remove(id)) set.add(id);
    });
    prefs.setStringList(key, set.toList());
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final items = entries.where(_matches).toList();
    final read = items.where((e) => completed.contains(e['id'])).length;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      itemCount: items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(
            children: [
              if (!reading)
                CompanionHeading(
                  widget.memorial ? 'الدعاء للمتوفى' : 'الأذكار والأدعية',
                  widget.memorial
                      ? 'رحم الله من رحلوا وجعل دعاءنا لهم نورًا.'
                      : 'أذكار وأدعية من مكتبة حصن المسلم',
                  widget.memorial
                      ? Icons.favorite_outline
                      : Icons.auto_awesome_outlined,
                ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.memorial && !reading)
                      TextFormField(
                        initialValue: name,
                        maxLength: 160,
                        decoration: const InputDecoration(
                          labelText: 'اسم المتوفى (اختياري)',
                          helperText: 'للعرض فقط دون تغيير نص الدعاء',
                        ),
                        onChanged: (v) => setState(() => name = v),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(name.isEmpty ? 'المجموعات' : name),
                      subtitle: Text(
                        Companion.digits(
                          '$read من ${items.length} مكتملة اليوم',
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: reading ? 'إنهاء القراءة' : 'وضع القراءة',
                        onPressed: () => setState(() => reading = !reading),
                        icon: Icon(
                          reading ? Icons.close : Icons.menu_book_outlined,
                        ),
                      ),
                    ),
                    LinearProgressIndicator(
                      value: items.isEmpty ? 0 : read / items.length,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 10),
                    if (!reading)
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          for (final label
                              in widget.memorial
                                  ? ['للمتوفى', 'المفضلة']
                                  : [
                                      'الكل',
                                      'الصباح',
                                      'المساء',
                                      'بعد الصلاة',
                                      'النوم',
                                      'أدعية',
                                      'المفضلة',
                                    ])
                            ChoiceChip(
                              label: Text(label),
                              showCheckmark: false,
                              selected: label == group,
                              selectedColor: c.primary,
                              labelStyle: TextStyle(
                                color: group == label
                                    ? c.onPrimary
                                    : c.onSurface,
                              ),
                              onSelected: (_) => setState(() => group = label),
                            ),
                        ],
                      ),
                    if (!reading)
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () => context.push(
                              widget.memorial ? '/dedications' : '/azkar',
                            ),
                            child: Text(
                              widget.memorial
                                  ? 'صفحات الإهداء'
                                  : 'الأذكار المنشورة',
                            ),
                          ),
                          if (!widget.memorial)
                            TextButton(
                              onPressed: () => context.push('/dua'),
                              child: const Text('الأدعية المنشورة'),
                            ),
                          TextButton(
                            onPressed: () => context.push('/worship/reminders'),
                            child: const Text('التذكيرات'),
                          ),
                        ],
                      ),
                    if (ready && items.isEmpty)
                      const Text('لا توجد عناصر في هذه المجموعة.'),
                  ],
                ),
              ),
              if (ready && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('لا توجد عناصر هنا. أضف ما تحب من رمز القلب.'),
                ),
              const SizedBox(height: 14),
            ],
          );
        }
        final e = items[i - 1];
        final id = e['id'] as String;
        final text = e['text'] as String;
        final done = completed.contains(id);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Panel(
            color: widget.memorial ? c.secondaryContainer : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!reading)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (e['categories'] as List).first.toString(),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'المفضلة',
                        icon: Icon(
                          favorites.contains(id)
                              ? Icons.favorite
                              : Icons.favorite_border,
                        ),
                        onPressed: () =>
                            _toggle(favorites, 'favorites.$namespace', id),
                      ),
                      IconButton(
                        tooltip: 'مشاركة',
                        icon: const Icon(Icons.ios_share_outlined),
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: '$text\n${e["source"]}'),
                        ),
                      ),
                    ],
                  ),
                SelectableText(
                  text,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: reading ? 30 : 24,
                    height: 2,
                    color: c.onSurface,
                  ),
                ),
                if (!reading)
                  Text(
                    e['source'] as String? ?? '',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                OutlinedButton.icon(
                  onPressed: () =>
                      _toggle(completed, 'read.$namespace.$today', id),
                  icon: Icon(done ? Icons.check_circle : Icons.circle_outlined),
                  label: Text(done ? 'تمت القراءة' : 'تسجيل القراءة'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// زاوية المسار الأعظم من موقع الصلاة إلى الكعبة بالنسبة للشمال الحقيقي.
double qiblaBearing(double lat, double lng) {
  const r = math.pi / 180;
  final delta = (39.826206 - lng) * r;
  return (math.atan2(
                math.sin(delta),
                math.cos(lat * r) * math.tan(21.422487 * r) -
                    math.sin(lat * r) * math.cos(delta),
              ) /
              r +
          360) %
      360;
}

class QiblaPage extends ConsumerStatefulWidget {
  const QiblaPage({super.key});
  @override
  ConsumerState<QiblaPage> createState() => _QiblaState();
}

class _QiblaState extends ConsumerState<QiblaPage> with WidgetsBindingObserver {
  double? bearing;
  double? heading;
  bool usingSavedLocation = false;
  String? issue;
  Future<bool> Function()? settings;
  StreamSubscription<dynamic>? sensor;
  int generation = 0;
  bool requestingPermission = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start(ask: true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      generation++;
      sensor?.cancel();
      sensor = null;
    } else if (state == AppLifecycleState.resumed &&
        !requestingPermission &&
        sensor == null) {
      _start();
    }
  }

  Future<void> _start({bool ask = false}) async {
    final token = ++generation;
    bool active() => mounted && token == generation;
    void fail(String text, [Future<bool> Function()? open]) {
      if (!active()) return;
      sensor?.cancel();
      sensor = null;
      setState(() {
        issue = text;
        settings = open;
        heading = null;
      });
    }

    setState(() {
      issue = null;
      settings = null;
      bearing = null;
      heading = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        fail(
          'شغّل خدمة الموقع ليتحدد اتجاه القبلة تلقائيًا.',
          Geolocator.openLocationSettings,
        );
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (ask && permission == LocationPermission.denied && active()) {
        requestingPermission = true;
        try {
          permission = await Geolocator.requestPermission();
        } finally {
          requestingPermission = false;
        }
        if (!active() && mounted) {
          await _start();
          return;
        }
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        fail(
          'اسمح بالوصول إلى الموقع أثناء استخدام البوصلة.',
          Geolocator.openAppSettings,
        );
        return;
      }
      if (!active()) return;
      Future<void> point(double lat, double lng, {required bool saved}) async {
        await sensor?.cancel();
        if (!active()) return;
        setState(() {
          bearing = qiblaBearing(lat, lng);
          usingSavedLocation = saved;
          issue = null;
        });
        const unavailable = 'تعذّرت قراءة حساس البوصلة على هذا الجهاز.';
        if (kIsWeb || (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS)) {
          fail(unavailable);
          return;
        }
        sensor = const EventChannel('azkar/heading')
            .receiveBroadcastStream([lat, lng])
            .timeout(
              const Duration(seconds: 8),
              onTimeout: (sink) {
                if (heading == null) sink.addError(TimeoutException('heading'));
              },
            )
            .listen(
              (value) {
                if (active() && value is num && value.isFinite) {
                  setState(() => heading = value.toDouble() % 360);
                }
              },
              onError: (_) => fail(unavailable),
              onDone: () => fail(unavailable),
            );
      }

      // Never wait for a fresh network fix before starting the motion sensor
      // when Android or this account already has device coordinates.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final cached = await Geolocator.getLastKnownPosition().timeout(
            const Duration(seconds: 1),
          );
          if (active() && cached != null) {
            await point(cached.latitude, cached.longitude, saved: true);
          }
        } catch (_) {
          // Some devices disable the fused location cache.
        }
        if (active() && bearing == null) {
          try {
            final id = ref.read(localUserIdProvider);
            final saved = await ref
                .read(localPrayerScheduleLocationStoreProvider)
                .resolve(userId: id, preferences: ReminderPreferences.defaults);
            if (active() &&
                ref.read(localUserIdProvider) == id &&
                saved?.latitude != null &&
                saved?.longitude != null) {
              await point(saved!.latitude!, saved.longitude!, saved: true);
            }
          } catch (_) {
            // First use can have no saved device coordinates.
          }
        }
      }
      if (!active()) return;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (active()) await point(pos.latitude, pos.longitude, saved: false);
    } catch (_) {
      if (bearing != null) return;
      fail('تعذّر تحديد موقعك. تأكد من إشارة الموقع وحاول مجددًا.');
    }
  }

  @override
  void dispose() {
    generation++;
    WidgetsBinding.instance.removeObserver(this);
    sensor?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final bearing = this.bearing;
    final heading = this.heading;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const CompanionHeading(
          'اتجاه القبلة',
          'ضع الهاتف أفقيًا ولفّه حتى يشير السهم لأعلى.',
          Icons.explore_outlined,
        ),
        Panel(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('بوصلة القبلة'),
                subtitle: Text(
                  issue ??
                      (bearing == null
                          ? 'جارٍ تحديد موقعك…'
                          : heading == null
                          ? 'جارٍ قراءة البوصلة…'
                          : usingSavedLocation
                          ? 'حسب آخر موقع معروف للجهاز'
                          : 'الموقع الحالي'),
                ),
                trailing: heading != null ? const Text('مباشر') : null,
              ),
              if (issue != null)
                OutlinedButton(
                  onPressed: () async {
                    if (settings != null) {
                      await settings!();
                    } else {
                      await _start(ask: true);
                    }
                  },
                  child: Text(
                    settings == null ? 'إعادة المحاولة' : 'فتح الإعدادات',
                  ),
                )
              else if (heading == null)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(),
                ),
              if (bearing != null && heading != null)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: Transform.rotate(
                              angle: -heading * math.pi / 180,
                              child: CustomPaint(painter: _Compass(c, bearing)),
                            ),
                          ),
                          Text(
                            Companion.digits('${bearing.round()}°'),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const Align(
                            alignment: Alignment.topCenter,
                            child: Icon(Icons.arrow_drop_down),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (bearing != null)
                Text(
                  'القبلة على زاوية ${Companion.digits(bearing.round())}° من الشمال الحقيقي',
                ),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('معايرة البوصلة'),
                    content: const Text(
                      'أبعد الهاتف عن المعادن، وحرّكه بشكل رقم 8 ثم ضعه أفقيًا.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('تم'),
                      ),
                    ],
                  ),
                ),
                child: const Text('معايرة البوصلة'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Compass extends CustomPainter {
  _Compass(this.colors, this.bearing);
  final ColorScheme colors;
  final double bearing;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.translate(r, r);
    final p = Paint()..color = colors.secondaryContainer;
    canvas.drawCircle(Offset.zero, r - 9, p);
    canvas.drawCircle(Offset.zero, r - 24, p..color = colors.surface);
    for (var i = 0; i < 120; i++) {
      p
        ..color = i % 10 == 0 ? colors.primary : colors.secondary
        ..strokeWidth = i % 10 == 0 ? 2 : 1;
      canvas.drawLine(
        Offset(0, 26 - r),
        Offset(0, (i % 10 == 0 ? 39 : 31) - r),
        p,
      );
      canvas.rotate(math.pi / 60);
    }
    for (var i = 0; i < 4; i++) {
      final text = TextPainter(
        text: TextSpan(
          text: ['ش', 'ق', 'ج', 'غ'][i],
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      text.paint(
        canvas,
        Offset(
          math.sin(i * math.pi / 2) * (r - 55) - text.width / 2,
          -math.cos(i * math.pi / 2) * (r - 55) - text.height / 2,
        ),
      );
    }
    canvas.rotate(bearing * math.pi / 180);
    canvas.drawPath(
      Path()
        ..moveTo(0, 34 - r)
        ..lineTo(13, -42)
        ..lineTo(0, -53)
        ..lineTo(-13, -42)
        ..close(),
      p..color = colors.primary,
    );
  }

  @override
  bool shouldRepaint(_Compass old) =>
      old.colors != colors || old.bearing != bearing;
}

class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: const [
      CompanionHeading(
        '٣٠ يومًا من المتابعة',
        'الاستمرارية عادات صغيرة، والأرقام تصف ما سجلته فقط.',
        Icons.bar_chart_rounded,
      ),
      HomeDailyWorshipSection(),
    ],
  );
}
