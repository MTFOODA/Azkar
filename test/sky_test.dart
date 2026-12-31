import 'package:azkar/features/ramadan/domain/sky.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('حدود الشروق والمغرب متطابقة بين الهاتف والتطبيق', () {
    final times = [
      5,
      6,
      12,
      15,
      18,
      20,
    ].map((h) => DateTime.utc(2026, 1, 1, h).millisecondsSinceEpoch).toList();
    final sky = SkyDay(times);
    final frames = sky.frames();
    for (final mark in times) {
      final frame = frames.singleWhere((f) => f.first == mark);
      final state = sky.at(DateTime.fromMillisecondsSinceEpoch(mark));
      expect(frame[4], state.sun ?? -1);
      expect(frame.sublist(1, 4), state.colors.map((c) => c.toARGB32()));
    }
    for (var h = 0; h < 24; h++) {
      final state = sky.at(DateTime.utc(2026, 1, 1, h));
      expect(state.sun == null, h < 6 || h >= 18);
    }
    expect(sky.at(DateTime.utc(2026, 1, 1, 12)).sun, .5);
    expect(sky.at(DateTime.utc(2026, 1, 1, 5, 59, 59)).sun, isNull);
  });
}
