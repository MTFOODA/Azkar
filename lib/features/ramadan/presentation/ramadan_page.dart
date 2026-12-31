import '../../home/presentation/home_page.dart';
import '../../../core/design/companion.dart';

import 'dart:math' as math;

import '../domain/sky.dart';
import '../../home_widget/data/widget_layout_preferences.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:timezone/timezone.dart' as timezone;

import '../../../core/design/app_palette.dart';
import '../../../core/providers/app_providers.dart';

import '../domain/ramadan_calendar.dart';
import '../../../features/reminders/domain/reminder_preferences.dart';
import '../../prayer_times/domain/prayer_time_models.dart';

/// Location-aware Ramadan timetable based on the app's configured prayer method.
/// Hijri dates are calculated calendar metadata and are not moon-sighting claims.
class RamadanPage extends ConsumerStatefulWidget {
  const RamadanPage({super.key, this.phase});
  final int? phase;

  @override
  ConsumerState<RamadanPage> createState() => _RamadanPageState();
}

class _RamadanPageState extends ConsumerState<RamadanPage>
    with SingleTickerProviderStateMixin {
  List<PrayerDay> _days = const [];
  PrayerLocation? _location;
  String? _timezoneId;
  String? _message;
  bool _loading = true;
  int _selected = 0;
  Timer? _clock;
  SkyDay? _today;
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 65),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;
      final zone = _timezoneId;
      if (zone != null &&
          !_loading &&
          !DateUtils.isSameDay(
            _date,
            PrayerTimeZones.localDateTime(DateTime.now(), zone),
          )) {
        _loading = true;
        unawaited(_load());
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _glow.dispose();
    super.dispose();
  }

  DateTime? _date;

  /// نختار الشهر الجاري أو التالي ونحتفظ بأوقات اليوم الفعلية للسماء.
  Future<void> _load() async {
    final userId = ref.read(localUserIdProvider);
    try {
      PrayerTimeZones.initialize();
      final settings =
          (await ref.read(reminderPreferencesLocalStoreProvider).read(userId))
              ?.preferences ??
          ReminderPreferences.defaults;
      final location = await ref
          .read(localPrayerScheduleLocationStoreProvider)
          .resolve(userId: userId, preferences: settings);
      if (location == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _message = 'حدّد موقع الصلاة لعرض الإمساكية.';
          });
        }
        return;
      }
      final now = DateTime.now();
      final service = ref.read(prayerTimesServiceProvider);
      Future<PrayerCalendar> fetch(int year, int month) =>
          service.fetchMonthlyCalendar(
            location: location,
            month: PrayerMonth(year, month),
            calculationMethod: settings.calculationMethod,
            asrMethod: settings.asrMethod,
          );
      var current = await fetch(now.year, now.month);
      final local = PrayerTimeZones.localDateTime(now, current.timezoneId);
      if (current.dayForInstant(now) == null) {
        current = await fetch(local.year, local.month);
      }
      final today = current.dayForInstant(now)!;
      if (!mounted) return;
      setState(() {
        _today = SkyDay.fromDay(today);
        _date = today.localDate;
        _timezoneId = current.timezoneId;
        _location = location;
      });
      final days = await loadRamadanDays(today, current, fetch);
      if (!mounted) {
        return;
      }
      setState(() {
        _days = days.take(30).toList(growable: false);
        _location = location;
        _selected = math.max(
          0,
          _days.indexWhere((d) => d.localDate == today.localDate),
        );
        _message = null;
        _loading = false;
        if (_days.isEmpty) {
          _message = 'لا تتوفر تواريخ رمضان المحسوبة حالياً.';
        }
      });
      await _syncNativeWidget(_days);
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _message = 'تعذر تحميل مواقيت الصلاة. تحقق من الموقع والاتصال.';
      });
    }
  }

  /// Arabic documentation: يرسل للفجر والمغرب لقطة محسوبة لتحديث ودجت رمضان.
  Future<void> _syncNativeWidget(List<PrayerDay> days) async {
    if (days.isEmpty) return;
    final now = PrayerTimeZones.localDateTime(DateTime.now(), _timezoneId!);
    final day = days.firstWhere(
      (item) =>
          !item.localDate.isBefore(DateTime.utc(now.year, now.month, now.day)),
      orElse: () => days.last,
    );
    final hijriDay = day.hijri?.day;
    final fajr = day.timeFor(PrayerName.fajr);
    final maghrib = day.timeFor(PrayerName.maghrib);
    try {
      await ref
          .read(nativeWidgetBridgeProvider)
          .updateSnapshot(
            key: 'ramadan',
            title: 'رمضان والإمساكية',
            primary:
                'الفجر ${DateFormat.Hm('ar').format(fajr)} · المغرب ${DateFormat.Hm('ar').format(maghrib)}',
            secondary:
                '${hijriDay == null ? 'رمضان حسابياً' : 'يوم $hijriDay من رمضان'} · الإمساك عند الفجر',
            route: '/worship/ramadan',
            details: {
              'timezone': _timezoneId,
              'days': [
                for (final d in days)
                  [
                    d.hijri!.day,
                    d.timeFor(PrayerName.fajr).millisecondsSinceEpoch,
                    d.timeFor(PrayerName.maghrib).millisecondsSinceEpoch,
                  ],
              ],
            },
            namespace: ref.read(localUserIdProvider),
          );
    } on Object {
      // Keep the timetable usable if native widget refresh is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prefs = ref
        .watch(inAppWidgetLayoutProvider)
        .entries
        .firstWhere((e) => e.key == 'ramadan');
    final moving =
        _today != null &&
        prefs.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (moving != _glow.isAnimating) {
      if (moving) {
        _glow.repeat();
      } else {
        _glow.stop();
      }
    }
    final sky = _today;
    final phase = widget.phase;
    final preview = sky == null || phase == null || phase < 0 || phase > 6
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            phase == 0
                ? sky.times.first - 3600000
                : sky.times[phase - 1] + 60000,
          );
    return ListView(
      padding: const EdgeInsets.only(bottom: AppPalette.spaceXl),
      children: [
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppPalette.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HomeHero(
                ramadan: true,
                animate: prefs.animate,
                footer: _days.isNotEmpty && prefs.countdown
                    ? _CountdownCard(
                        moving: moving,
                        day: _days[_selected],
                        timezoneId: _timezoneId!,
                      )
                    : null,
                caption: _location == null
                    ? 'مواقيت الفجر والإفطار حسب موقع الصلاة'
                    : 'إمساكية ${_location!.label} · مواقيت محسوبة',
              ),
              const SizedBox(height: 16),
              if (sky != null)
                RepaintBoundary(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: CustomPaint(
                      size: const Size(double.infinity, 154),
                      painter: PrayerSkyPainter(sky, _glow, preview),
                    ),
                  ),
                ),
              const SizedBox(height: AppPalette.spaceMd),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_message case final message?)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Text(message, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await context.push('/worship/location');
                            if (mounted) {
                              setState(() => _loading = true);
                              await _load();
                            }
                          },
                          icon: const Icon(Icons.place_outlined),
                          label: const Text('إعدادات موقع الصلاة'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_days.isNotEmpty) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_month_outlined),
                          title: Text(
                            'تقويم رمضان',
                            style: theme.textTheme.titleMedium,
                          ),
                          subtitle: Text(
                            '${_location?.label ?? ""} · اختر يومًا لعرض مواقيته',
                          ),
                          trailing: IconButton(
                            tooltip: 'إعدادات الموقع',
                            onPressed: () async {
                              await context.push('/worship/location');
                              if (mounted) {
                                setState(() {
                                  _loading = true;
                                  _days = const [];
                                });
                                await _load();
                              }
                            },
                            icon: const Icon(Icons.tune),
                          ),
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 6,
                          mainAxisExtent: 50,
                          mainAxisSpacing: 7,
                          crossAxisSpacing: 7,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            for (var i = 0; i < _days.length; i++)
                              Tooltip(
                                message: DateFormat(
                                  'd MMMM',
                                  'ar',
                                ).format(_days[i].localDate),
                                child: Material(
                                  animationDuration: Companion.motion(
                                    context,
                                    Companion.micro,
                                  ),
                                  color: i == _selected
                                      ? theme.colorScheme.primary
                                      : theme.scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(11),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(11),
                                    onTap: () => setState(() => _selected = i),
                                    child: Center(
                                      child: Text(
                                        Companion.digits(_days[i].hijri!.day),
                                        style: TextStyle(
                                          color: i == _selected
                                              ? theme.colorScheme.onPrimary
                                              : theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AnimatedSwitcher(
                          duration: Companion.motion(context),
                          child: Text(
                            Companion.digits(
                              '${_days[_selected].hijri!.day} رمضان · ${DateFormat.yMMMMEEEEd('ar').format(_days[_selected].localDate)}',
                            ),
                            key: ValueKey(_selected),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _TimeRow(
                          label: 'الإمساك · الفجر',
                          time: _days[_selected].timeFor(PrayerName.fajr),
                        ),
                        _TimeRow(
                          label: 'الإفطار · المغرب',
                          time: _days[_selected].timeFor(PrayerName.maghrib),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'تعتمد المواقيت على موقع الصلاة وطريقة الحساب المحفوظين. قد تختلف بداية رمضان بحسب الجهات المحلية لرؤية الهلال.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CountdownCard extends StatelessWidget {
  const _CountdownCard({
    required this.moving,
    required this.day,
    required this.timezoneId,
  });
  final bool moving;
  final PrayerDay day;
  final String timezoneId;

  @override
  Widget build(BuildContext context) {
    final now = timezone.TZDateTime.from(
      DateTime.now(),
      PrayerTimeZones.location(timezoneId),
    );
    final fajr = day.timeFor(PrayerName.fajr);
    final maghrib = day.timeFor(PrayerName.maghrib);
    final fasting = !now.isBefore(fajr) && now.isBefore(maghrib);
    final target = fasting ? maghrib : fajr;
    final remaining = target.difference(now);
    final days = remaining.inDays;
    String pair(int n) => n.toString().padLeft(2, '0');
    final time =
        '${pair(remaining.inHours % 24)}:${pair(remaining.inMinutes % 60)}:${pair(remaining.inSeconds % 60)}';
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xb812291e),
        border: Border.all(color: const Color(0x90e7c48a)),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Color(0xffffe5b6),
          fontFamily: 'IBMPlexSansArabic',
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.access_time_rounded,
              size: 17,
              color: Color(0xffffe5b6),
            ),
            if (!target.isAfter(now))
              const Text('انتهى صيام اليوم المحدد')
            else ...[
              Text(fasting ? 'متبقٍ على الإفطار' : 'متبقٍ على الإمساك'),
              if (days > 0) Text(Companion.digits('$days يوم')),
              AnimatedSwitcher(
                duration: moving ? Companion.micro : Duration.zero,
                child: Text(
                  Companion.digits(time),
                  textDirection: TextDirection.ltr,
                  key: ValueKey(remaining.inSeconds),
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({required this.label, required this.time});
  final String label;
  final timezone.TZDateTime time;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    trailing: Text(
      DateFormat.jm('ar').format(time),
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

/// مسار توضيحي، لا يدّعي حساب الارتفاع الفلكي. يُعاد رسم السماء وحدها مع حركة السحب.
class PrayerSkyPainter extends CustomPainter {
  PrayerSkyPainter(this.day, this.motion, this.preview)
    : super(repaint: motion);
  final SkyDay day;
  final Animation<double> motion;
  final DateTime? preview;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final state = day.at(preview ?? DateTime.now());
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: state.colors,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint);
    paint.shader = null;
    final t = motion.value;
    if (state.night > 0) {
      paint.color = Colors.white.withValues(alpha: .8 * state.night);
      for (var i = 0; i < 54; i++) {
        canvas.drawCircle(
          Offset((i * 79 % 101) * w / 101, (i * i * 17 % 97) * h / 121),
          .45 + i % 3 * .36,
          paint,
        );
      }
      final moon = Offset(
        w * (.74 + .045 * math.cos(2 * math.pi * t)),
        h * .28,
      );
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: moon, radius: h * .105)),
          Path()..addOval(
            Rect.fromCircle(
              center: moon + Offset(h * .041, -h * .03),
              radius: h * .095,
            ),
          ),
        ),
        paint,
      );
    }
    if (state.sun case final sun?) {
      final center = Offset(
        w * (.10 + .80 * sun),
        h * (.83 - .63 * math.sin(sun * math.pi)),
      );
      final r = h * .084;
      paint.shader = const RadialGradient(
        colors: [Color(0xffffefbc), Color(0x55fff5b7), Color(0x00ffe7ac)],
        stops: [0, .35, 1],
      ).createShader(Rect.fromCircle(center: center, radius: r * 4));
      canvas.drawCircle(center, r * 4, paint);
      paint
        ..shader = null
        ..color = const Color(0xfffff3c6);
      canvas.drawCircle(center, r, paint);
      paint.color = const Color(0x28ffffff);
      for (var i = 0; i < 4; i++) {
        final cx = ((i * .31 + t) % 1 * 1.6 - .3) * w;
        for (var j = -2; j <= 2; j++) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(cx + j * w * .043, h * (.23 + i * .10)),
              width: w * .11,
              height: h * (.12 - j.abs() * .035),
            ),
            paint,
          );
        }
      }
    }
    for (var i = 0; i < 2; i++) {
      final y = h * (.81 + i * .09);
      paint.color = Color.lerp(
        const Color(0xff06142a),
        state.colors.first,
        i == 0 ? .56 : .30,
      )!.withValues(alpha: .64);
      canvas.drawPath(
        Path()
          ..moveTo(0, y)
          ..cubicTo(w * .23, y - h * .25, w * .35, y + h * .31, w * .61, y)
          ..quadraticBezierTo(w * .82, y - h * .24 + i * h * .1, w, y)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(PrayerSkyPainter old) => true;
}

/// تفضّل البطاقة التقويم المحلي، وتعيد القراءة عند تغيّر اليوم.
class RamadanHomeSky extends ConsumerStatefulWidget {
  const RamadanHomeSky({required this.animate, super.key});
  final bool animate;
  @override
  ConsumerState<RamadanHomeSky> createState() => _RamadanHomeSkyState();
}

/// يحافظ على المؤقت خلال تغييرات التفضيلات ويوقفه عند مغادرة الشاشة.
class _RamadanHomeSkyState extends ConsumerState<RamadanHomeSky>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 65),
  );
  Timer? _timer;
  SkyDay? _day;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (TickerMode.valuesOf(context).enabled) _load();
    });
  }

  /// لا يتطلب الرسم إدخال موقع أو تفعيل إذن جديد.
  Future<void> _load() async {
    final id = ref.read(localUserIdProvider);
    final store = ref.read(localPrayerScheduleLocationStoreProvider);
    final service = ref.read(prayerTimesServiceProvider);
    try {
      final prefs =
          (await ref.read(reminderPreferencesLocalStoreProvider).read(id))
              ?.preferences ??
          ReminderPreferences.defaults;
      final location = await store.resolve(userId: id, preferences: prefs);
      if (location == null) return;
      final now = DateTime.now();
      final calendar = await service.fetchCalendarForInstant(
        location: location,
        instant: now,
        calculationMethod: prefs.calculationMethod,
        asrMethod: prefs.asrMethod,
      );
      final today = calendar.dayForInstant(now);
      if (mounted && today != null && ref.read(localUserIdProvider) == id) {
        setState(() {
          _day = SkyDay.fromDay(today);
        });
      }
    } on Object {
      /* تبقى الخلفية الأصلية عند غياب التقويم. */
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final move =
        _day != null &&
        widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (move != _motion.isAnimating) {
      if (move) {
        _motion.repeat();
      } else {
        _motion.stop();
      }
    }
    final day = _day;
    return day == null
        ? const ColoredBox(color: Color(0xff102a23))
        : RepaintBoundary(
            child: CustomPaint(
              painter: PrayerSkyPainter(day, _motion, null),
              child: const ColoredBox(color: Color(0x8506142a)),
            ),
          );
  }
}
