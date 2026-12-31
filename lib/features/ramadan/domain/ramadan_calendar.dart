import '../../prayer_times/domain/prayer_time_models.dart';

/// Returns one calculated Hijri Ramadan month, avoiding accidental joins across
/// calendar years when the fetched Gregorian range contains two Ramadans.
List<PrayerDay> calculatedRamadanDays(Iterable<PrayerDay> source) {
  final days = source.where((day) => day.hijri?.month == 9).toList()
    ..sort((a, b) => a.localDate.compareTo(b.localDate));
  if (days.isEmpty) return const [];
  final year = days.first.hijri!.year;
  return List.unmodifiable(
    days.where((day) => day.hijri!.year == year).take(30),
  );
}

/// يحدّد شهر رمضان الجاري أو القادم، ويضم بدايته إن سبقت الشهر الميلادي الحالي.
Future<List<PrayerDay>> loadRamadanDays(
  PrayerDay today,
  PrayerCalendar current,
  Future<PrayerCalendar> Function(int, int) fetch,
) async {
  final local = today.localDate;
  final fetchedDays = <PrayerDay>[];
  final inRamadan = today.hijri?.month == 9;
  final start = inRamadan && today.hijri!.day > local.day ? -1 : 0;
  for (var offset = start; offset < 15; offset++) {
    final month = DateTime.utc(local.year, local.month + offset);
    final calendar = offset == 0
        ? current
        : await fetch(month.year, month.month);

    for (final day in calendar.days) {
      if (day.hijri?.month != 9) continue;
      if (inRamadan
          ? day.hijri!.year != today.hijri!.year
          : day.localDate.isBefore(today.localDate)) {
        continue;
      }
      fetchedDays.add(day);
    }
    if (fetchedDays.isNotEmpty &&
        (calendar.days.last.hijri?.month != 9 || fetchedDays.length >= 30)) {
      break;
    }
  }

  return calculatedRamadanDays(fetchedDays);
}
