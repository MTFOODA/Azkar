import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The body of each verse is followed by its unbreakable number and one space.
/// Breaks replace that space or an ordinary inter-word space, keeping the UTF-16
/// positions used by tafsir, selection and bookmarks unchanged.
class MushafParagraph extends StatelessWidget {
  const MushafParagraph({
    super.key,
    required this.spans,
    required this.style,
    this.paragraphKey,
  });

  final List<TextSpan> spans;
  final TextStyle style;
  final GlobalKey? paragraphKey;

  // Bind stop signs to the preceding word and a rub' marker to the next.
  // Only the measurement string changes. The displayed characters, tap offsets
  // and original dataset remain the same.
  static final _stop = RegExp(r' (?=[\u06d6-\u06dc\u06e9])|(?<=\u06de) ');

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final font = DefaultTextStyle.of(context).style.merge(style);
      final em = scaler.scale(font.fontSize!);
      final text = spans.map((s) => s.text!).join();
      final words = text.replaceAll(_stop, '\u00a0').trimRight().split(' ');
      // One layout pass measures every word with its own diacritics, number and
      // font size. The first two lines measure Amiri's native space advance.
      final measure = TextPainter(
        textDirection: TextDirection.rtl,
        textScaler: scaler,
        text: TextSpan(
          style: font,
          children: [
            const TextSpan(text: 'ا ا\nا\n'),
            for (final span in spans)
              TextSpan(
                text: span.text!
                    .replaceAll(_stop, '\u00a0')
                    .replaceAll(' ', '\n'),
                style: span.style,
              ),
          ],
        ),
      )..layout();
      final metrics = measure.computeLineMetrics();
      measure.dispose();
      final lines = <int, double>{};
      if (metrics.length >= words.length + 2 && box.maxWidth.isFinite) {
        final space = (metrics.first.width - 2 * metrics[1].width).clamp(
          0.0,
          em,
        );
        final widths = [
          for (var i = 0; i < words.length; i++) metrics[i + 2].width,
        ];
        final ends = balancedEnds(widths, space, box.maxWidth - 2, em);
        var start = 0;
        var offset = 0;
        for (final end in ends) {
          final gaps = end - start - 1;
          var width = space * gaps;
          for (var i = start; i < end; i++) {
            width += widths[i];
            offset += words[i].length + 1;
          }
          // Never stretch a two-word line across the entire page.
          lines[offset - 1] = gaps == 0 || end == words.length
              ? 0
              : ((box.maxWidth - 3 - width) / gaps).clamp(0.0, em * .14);
          start = end;
        }
      }
      final result = <TextSpan>[];
      final breaks = lines.keys.iterator;
      var hasBreak = breaks.moveNext();
      var offset = 0;
      for (final span in spans) {
        final source = span.text!;
        var from = 0;
        while (from < source.length) {
          final last = hasBreak ? breaks.current : text.length;
          final wrap = last < offset + source.length;
          final to = wrap ? last - offset : source.length;
          final spacing = lines[last] ?? 0;
          final fragment = source.substring(from, to);
          result.add(
            TextSpan(
              text: wrap
                  ? (last == text.length - 1 ? '$fragment ' : '$fragment\n')
                  : fragment,
              style: (span.style ?? const TextStyle()).copyWith(
                wordSpacing: fragment.contains(' ') ? spacing : 0,
              ),
              recognizer: span.recognizer,
              semanticsLabel: span.semanticsLabel,
            ),
          );
          from = to + 1;
          if (wrap) hasBreak = breaks.moveNext();
        }
        offset += source.length;
      }
      return Text.rich(
        TextSpan(children: result),
        key: paragraphKey,
        style: font,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        textWidthBasis: TextWidthBasis.parent,
        strutStyle: StrutStyle(
          fontFamily: font.fontFamily,
          fontSize: font.fontSize,
          height: font.height,
          leading: 0,
          forceStrutHeight: true,
        ),
      );
    },
  );

  /// Minimize raggedness across adjacent lines instead of stretching individual
  /// Arabic letters. A final short line costs less than a gap mid-paragraph.
  static List<int> balancedEnds(
    List<double> widths,
    double space,
    double maxWidth,
    double em,
  ) {
    final n = widths.length;
    final next = List<int>.filled(n, n);
    final costs = List<double>.filled(n + 1, double.infinity);
    costs[n] = 0;
    for (var i = n - 1; i >= 0; i--) {
      var used = 0.0;
      for (var j = i; j < n; j++) {
        used += widths[j] + (i == j ? 0 : space);
        if (used > maxWidth && j != i) break;
        final slack = math.max(0.0, maxWidth - used);
        final gap = math.max(0.0, slack - (j - i) * em * .14);
        // Prefer two balanced lines to leaving one short word at the end.
        final lastLineWeight = i == n - 1 ? .65 : .24;
        final penalty = j == n - 1
            ? slack * slack * lastLineWeight
            : gap * gap + slack * slack * .15;
        final cost = costs[j + 1] + penalty + em * em;
        if (cost < costs[i]) {
          costs[i] = cost;
          next[i] = j + 1;
        }
      }
    }
    return [for (var i = 0; i < n; i = next[i]) next[i]];
  }
}
