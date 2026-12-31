import 'package:azkar/core/design/companion.dart';
import 'package:azkar/features/notifications/data/local_notification_service.dart';
import 'package:azkar/features/notifications/data/notification_history_store.dart';
import 'package:azkar/features/notifications/domain/local_notification.dart';
import 'package:azkar/features/notifications/presentation/notification_history.dart';
import 'package:azkar/features/worship/presentation/companion_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Cairo and London have independent great-circle bearings', () {
    expect(qiblaBearing(30.0444, 31.2357), closeTo(136, 1));
    expect(qiblaBearing(51.5, -.12), closeTo(119, 1));
  });
  test('text stays readable against the three page colors', () {
    for (final t in [
      Companion.theme(ThemeData.light(), false),
      Companion.theme(ThemeData.dark(), false),
      Companion.theme(ThemeData.dark(), true),
    ]) {
      final a = t.colorScheme.onSurface.computeLuminance();
      final b = t.scaffoldBackgroundColor.computeLuminance();
      expect(
        (a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05)),
        greaterThan(4.5),
      );
    }
  });
  testWidgets('reduced motion and activation on narrow Arabic controls', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: CompanionEntrance(
              child: CompanionPress(
                onTap: () => taps++,
                child: const Text('اضغط'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(Companion.motion(tester.element(find.text('اضغط'))), Duration.zero);
    await tester.tap(find.text('اضغط'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
  testWidgets(
    'notification history groups actions and isolates local review state',
    (tester) async {
      NotificationActionEvent event(DateTime date) => NotificationActionEvent(
        notificationId: 123,
        accountFingerprint: LocalNotificationService.accountFingerprint('a'),
        stableKey: 'prayer.fajr',
        actionId: null,
        receivedAt: date,
        wasColdStart: false,
      );
      await NotificationHistoryStore.record('b', event(DateTime(2025)));
      await NotificationHistoryStore.record('a', event(DateTime(2026, 12, 24)));
      await NotificationHistoryStore.record('a', event(DateTime(2026, 12, 30)));
      expect(await NotificationHistoryStore.read('b'), isEmpty);
      expect(await NotificationHistoryStore.read('a'), hasLength(2));
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: NotificationHistory(userId: 'a'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExpansionTile), findsAtLeastNWidgets(4));
      await tester.tap(find.text('قراءة الكل'));
      await tester.pumpAndSettle();
      expect(await NotificationHistoryStore.reviewed('a'), hasLength(2));
      expect(await NotificationHistoryStore.reviewed('b'), isEmpty);
    },
  );
}
