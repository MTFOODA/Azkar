import 'dart:async';

import 'package:azkar/features/worship/presentation/companion_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

Position _position(double latitude) => Position(
  longitude: 31,
  latitude: latitude,
  timestamp: DateTime.utc(2026),
  accuracy: 30,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

class _Location extends GeolocatorPlatform {
  final fresh = Completer<Position>();
  bool enabled = true;
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => _position(30);
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      fresh.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const compass = EventChannel('azkar/heading');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final original = GeolocatorPlatform.instance;
  final samples = <Object?>[];
  late _Location location;
  late MockStreamHandlerEventSink sink;
  void registerFakes() {
    samples.clear();
    GeolocatorPlatform.instance = location = _Location();
    messenger.setMockStreamHandler(
      compass,
      MockStreamHandler.inline(
        onListen: (arguments, events) {
          samples.add(arguments);
          sink = events;
        },
      ),
    );
  }

  tearDown(() {
    messenger.setMockStreamHandler(compass, null);
    GeolocatorPlatform.instance = original;
  });
  const page = ProviderScope(
    child: MaterialApp(home: Scaffold(body: QiblaPage())),
  );
  testWidgets(
    'Starts automatically with device coordinates and updates after the fix',
    (tester) async {
      registerFakes();
      await tester.pumpWidget(page);
      await tester.pump();
      sink.success(130.0);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('مباشر'), findsOneWidget);
      expect(find.text('حسب آخر موقع معروف للجهاز'), findsOneWidget);
      expect(find.byType(Slider), findsNothing);
      location.fresh.complete(_position(29));
      await tester.pump();
      // EventChannel cancellation can complete on the platform event loop.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      sink.success(130.0);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('الموقع الحالي'), findsOneWidget);
      expect(samples, [
        [30.0, 31.0],
        [29.0, 31.0],
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
  testWidgets('No arbitrary bearing or slider with location switched off', (
    tester,
  ) async {
    registerFakes();
    location.enabled = false;
    await tester.pumpWidget(page);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(samples, isEmpty);
    expect(find.byType(Slider), findsNothing);
    expect(find.text('فتح الإعدادات'), findsOneWidget);
    expect(find.textContaining('الشمال الحقيقي'), findsNothing);
  });
}
