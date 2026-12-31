import 'package:azkar/features/quran/presentation/mushaf_paragraph.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Balances adjacent lines instead of stranding the final word', () {
    expect(MushafParagraph.balancedEnds([65, 65, 65, 65], 6, 208, 32), [2, 4]);
    expect(MushafParagraph.balancedEnds([270, 55, 50], 6, 200, 35), [1, 3]);
  });

  testWidgets('All eight sizes preserve verse offsets and bind stop signs', (
    tester,
  ) async {
    const spans = [
      TextSpan(text: 'الم'),
      TextSpan(text: '\u202f\u200f﴿١﴾\u200f '),
      TextSpan(text: 'ذلك الكتاب لا ريب ۛ فيه ۛ هدى للمتقين'),
      TextSpan(text: '\u202f\u200f﴿٢﴾\u200f '),
    ];
    final source = spans.map((s) => s.text).join();
    final key = GlobalKey();
    for (var i = 8; i <= 15; i++) {
      final size = 29 * i / 10;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 285,
                child: MushafParagraph(
                  spans: spans,
                  paragraphKey: key,
                  style: TextStyle(fontSize: size, height: 1.95),
                ),
              ),
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.byKey(key));
      final rendered = text.textSpan!.toPlainText(
        includeSemanticsLabels: false,
      );
      expect(rendered.replaceAll('\n', ' '), source);
      expect(rendered, isNot(contains('\nۛ')));
      expect(rendered, isNot(contains('\n\u202f')));
      final output = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(
        output.every(
          (span) => (span.style!.wordSpacing ?? 0) <= size * .14 + .001,
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
