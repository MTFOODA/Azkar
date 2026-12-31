import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../prayer_times/domain/prayer_time_models.dart';

/// نقاط المسار التوضيحي مشتركة بين الرسم المباشر ولقطات أندرويد.
/// يحدد الشروق والمغرب حصراً فترة ظهور قرص الشمس.
class SkyDay {
  SkyDay(this.times);
  factory SkyDay.fromDay(PrayerDay day) => SkyDay([
    for (final name in PrayerName.values)
      day.timeFor(name).millisecondsSinceEpoch,
  ]);
  final List<int> times;
  static const palette = [
    [0xff09152c, 0xff172d49, 0xff34485e],
    [0xff17233e, 0xff485579, 0xffdda5a2],
    [0xff799fc3, 0xfff6c49b, 0xffffdf9d],
    [0xff308ac8, 0xff7dcaef, 0xffd9f0f7],
    [0xff648fb7, 0xffbec8c1, 0xffedc27e],
    [0xff393967, 0xffb86c86, 0xffffa354],
    [0xff09152c, 0xff172d49, 0xff34485e],
  ];

  /// تنتقل الألوان تدريجياً في آخر جزء من كل فترة.
  ({List<Color> colors, double? sun, double night, int phase}) at(
    DateTime clock,
  ) {
    final t = clock.millisecondsSinceEpoch;
    final phase = times.where((v) => v <= t).length;
    double fraction(int a, int b) =>
        ((t - a) / math.max(1, b - a)).clamp(0.0, 1.0);
    final blend = phase == 6
        ? 0.0
        : fraction(
            times[phase] -
                (phase == 0
                    ? 1200000
                    : math.min(
                        3600000,
                        (times[phase] - times[phase - 1]) ~/ 2,
                      )),
            times[phase],
          );
    final daylight = t >= times[1] && t < times[4];
    final sun = !daylight
        ? null
        : t < times[2]
        ? .5 * fraction(times[1], times[2])
        : .5 + .5 * fraction(times[2], times[4]);
    return (
      phase: phase,
      colors: [
        for (var i = 0; i < 3; i++)
          Color.lerp(
            Color(palette[phase][i]),
            Color(palette[math.min(phase + 1, 6)][i]),
            blend,
          )!,
      ],
      sun: sun,
      night: phase == 0
          ? 1 - blend
          : phase == 6
          ? 1.0
          : phase == 5
          ? blend
          : 0.0,
    );
  }

  /// تُحسب مواضع الأجرام والألوان مرة واحدة لكل لقطة مدعومة في المشغّل.
  List<List<num>> frames() {
    final starts = [times.first - 86400000, ...times];
    return [
      for (var i = 0; i < starts.length; i++)
        for (
          var t = starts[i];
          t < (i == 6 ? starts[i] + 1 : starts[i + 1]);
          t += 1800000
        )
          if (i > 0 || t == starts.first || t >= times.first - 1800000)
            _frame(t),
    ];
  }

  List<num> _frame(int t) {
    final state = at(DateTime.fromMillisecondsSinceEpoch(t));
    return [
      t,
      ...state.colors.map((c) => c.toARGB32()),
      state.sun ?? -1,
      state.night,
    ];
  }
}
