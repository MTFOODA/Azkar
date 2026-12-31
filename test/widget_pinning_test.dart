import 'dart:async';

import 'package:azkar/core/providers/app_providers.dart';
import 'package:azkar/features/home_widget/data/native_widget_bridge.dart';
import 'package:azkar/features/home_widget/data/widget_layout_preferences.dart';
import 'package:azkar/features/home_widget/presentation/widget_settings_page.dart';
import 'package:azkar/features/mobile_platform/domain/mobile_runtime.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// يعزل التخزين فقط ويختبر واجهة الإضافة مع عقد القناة الفعلي.
class _Layout extends InAppWidgetLayoutController {
  @override
  InAppWidgetLayout build() => InAppWidgetLayout.defaults();
}

void main() {
  for (final scenario in [
    'submitted',
    'rejected',
    'unsupported',
    'exception',
    'rapid',
    'disposed',
    'registered',
  ]) {
    testWidgets('launcher pin $scenario', (tester) async {
      const channel = MethodChannel('azkar/feature_widgets');
      final messenger = tester.binding.defaultBinaryMessenger;
      final pending = Completer<bool>();
      var calls = 0;
      var reads = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getFeatureWidgetInstances':
            reads++;
            return scenario == 'registered' && calls > 0
                ? [
                    {'key': 'prayer', 'id': 47},
                  ]
                : [];
          case 'supportsPin':
            return scenario != 'unsupported';
          case 'requestPin':
            calls++;
            if (scenario == 'exception') {
              throw PlatformException(code: 'private_detail');
            }
            return pending.future;
          default:
            throw StateError(call.method);
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            inAppWidgetLayoutProvider.overrideWith(_Layout.new),
            nativeWidgetBridgeProvider.overrideWithValue(
              NativeWidgetBridge(
                runtime: const MobileRuntime(
                  isWeb: false,
                  targetPlatform: TargetPlatform.android,
                ),
              ),
            ),
          ],
          child: const MaterialApp(home: WidgetSettingsPage()),
        ),
      );
      await tester.tap(find.text('شاشة الهاتف'));
      await tester.pumpAndSettle();
      final add = find.byTooltip('إضافة إلى الشاشة الرئيسية').first;
      await tester.tap(add);
      if (scenario == 'rapid') await tester.tap(add);
      await tester.pump();
      if (scenario == 'disposed') await tester.pumpWidget(const SizedBox());
      pending.complete(scenario != 'rejected');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(calls, scenario == 'unsupported' ? 0 : 1);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('private_detail'), findsNothing);
      if (scenario != 'disposed') {
        expect(
          find.textContaining(switch (scenario) {
            'rejected' => 'لم يقبل',
            'unsupported' => 'اضغط مطولاً',
            'exception' => 'تعذّر',
            _ => 'أُرسل الطلب',
          }),
          findsOneWidget,
        );
        if (scenario == 'registered') {
          expect(reads, greaterThan(1));
          await tester.drag(find.byType(ListView).last, const Offset(0, -800));
          await tester.pumpAndSettle();
          expect(find.text('نسخة 47'), findsOneWidget);
        }
      }
    });
  }
}
