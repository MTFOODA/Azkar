import 'package:azkar/features/prayer_times/domain/prayer_time_models.dart';
import 'package:azkar/features/ramadan/domain/ramadan_calendar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

void main() {
  setUpAll(timezone_data.initializeTimeZones);

  test('keeps a single calculated Hijri Ramadan year in date order', () {
    final values = [
      _day(DateTime.utc(2030, 12, 1), 9, 1452),
      _day(DateTime.utc(2030, 1, 1), 9, 1451),
      _day(DateTime.utc(2030, 1, 2), 9, 1451),
      _day(DateTime.utc(2030, 2, 1), 10, 1451),
    ];

    final ramadan = calculatedRamadanDays(values);

    expect(ramadan.map((day) => day.hijri!.year), everyElement(1451));
    expect(ramadan.map((day) => day.localDate.day), [1, 2]);
  });

  test('caps a malformed or extended Ramadan listing at 30 days', () {
    final days = List.generate(
      31,
      (index) => _day(DateTime.utc(2031, 1, 1 + index), 9, 1452),
    );
    expect(calculatedRamadanDays(days), hasLength(30));
  });
}

PrayerDay _day(DateTime date, int hijriMonth, int hijriYear) {
  final zone = timezone.getLocation('Africa/Cairo');
  final times = {
    for (final name in PrayerName.values)
      name: timezone.TZDateTime(zone, date.year, date.month, date.day, 12),
  };
  return PrayerDay(
    localDate: date,
    times: times,
    hijri: PrayerHijriDate(
      day: date.day.clamp(1, 30),
      month: hijriMonth,
      year: hijriYear,
    ),
  );
}
