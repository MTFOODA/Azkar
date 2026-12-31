import 'package:azkar/core/providers/app_providers.dart';
import 'package:azkar/features/prayer_tracking/data/local_prayer_completion_store.dart';
import 'package:azkar/features/worship/presentation/daily_worship_summary_card.dart';
import 'package:azkar/features/worship/data/daily_worship_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ar'));
  testWidgets(
    'Friday has 18 independent controls across three cards, then 17 on Thursday',
    (tester) async {
      final db = await openNewInMemoryDatabase();
      addTearDown(db.close);
      final daily = DailyWorshipStore(databaseProvider: () async => db);
      await tester.binding.setSurfaceSize(const Size(340, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dailyWorshipStoreProvider.overrideWithValue(daily),
            localPrayerCompletionStoreProvider.overrideWithValue(
              LocalPrayerCompletionStore(databaseProvider: () async => db),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: DailyWorshipSummaryCard(
                  userId: 'local',
                  today: DateTime(2027, 1, 1),
                  prayerStates: const [],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final targets = find.byWidgetPredicate(
        (w) =>
            w is InkWell &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('goal-'),
      );
      expect(find.byType(Card), findsNWidgets(3));
      expect(targets, findsNWidgets(18));
      for (final goal in ['kahf_quran', 'asr_tasbeeh', 'asr_quran']) {
        await tester.tap(find.byKey(ValueKey('goal-$goal')));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('٣ من ١٨'), findsOneWidget);
      await tester.tap(find.byTooltip('اليوم السابق'));
      await tester.pumpAndSettle();
      expect(targets, findsNWidgets(17));
      expect(find.textContaining('٠ من ١٧'), findsOneWidget);
      expect(find.text('سورة الكهف'), findsNothing);
      await tester.tap(find.byTooltip('اليوم التالي'));
      await tester.pumpAndSettle();
      expect(find.textContaining('٣ من ١٨'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
