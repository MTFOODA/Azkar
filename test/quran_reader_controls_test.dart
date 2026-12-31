import 'package:azkar/features/quran/data/quran_reading_store.dart';
import 'package:azkar/features/quran/presentation/quran_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('reader exposes bounded Quran text size controls', (
    tester,
  ) async {
    final database = await openNewInMemoryDatabase();
    addTearDown(database.close);
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quranReadingStoreProvider.overrideWithValue(
            QuranReadingStore(databaseProvider: () async => database),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: QuranPage(initialSurah: 1)),
        ),
      ),
    );
    for (var tick = 0; tick < 8; tick++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();
    expect(find.byTooltip('Decrease Quran text size'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    await tester.tap(find.byTooltip('Increase Quran text size'));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(find.text('110%'), findsOneWidget);
    for (final size in [100, 90, 80, 80]) {
      await tester.tap(find.byTooltip('Decrease Quran text size'));
      await tester.pumpAndSettle();
      expect(find.text('$size%'), findsOneWidget);
    }
    for (final size in [90, 100, 110, 120, 130, 140, 150, 150]) {
      await tester.tap(find.byTooltip('Increase Quran text size'));
      await tester.pumpAndSettle();
      expect(find.text('$size%'), findsOneWidget);
    }
    expect(find.text('السورة التالية'), findsOneWidget);
    expect(find.text('السورة السابقة'), findsOneWidget);
    final previous = find.ancestor(
      of: find.byTooltip('السورة السابقة'),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(previous).onPressed, isNull);
    await tester.tap(find.byTooltip('السورة التالية'));
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(previous).onPressed, isNotNull);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(previous).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
