import 'dart:ui' show Brightness;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/presentation/code_highlighter.dart';

void main() {
  const match = TextStyle(backgroundColor: Color(0xFFFFFF00));
  const current = TextStyle(backgroundColor: Color(0xFFFF8800));
  const keyword = TextStyle(color: Color(0xFFD73A49));

  /// Leaf pieces of [span] as (text, style of the piece itself).
  List<(String, TextStyle?)> pieces(InlineSpan span) {
    final result = <(String, TextStyle?)>[];
    span.visitChildren((child) {
      if (child is TextSpan && child.text != null) {
        result.add((child.text!, child.style));
      }
      return true;
    });
    return result;
  }

  TextSpan mark(TextSpan span, List<CodeHighlight> highlights) =>
      markRanges(span, highlights, style: match, currentStyle: current);

  group('markRanges', () {
    test('returns the same span when there is nothing to mark', () {
      const span = TextSpan(text: 'hello');

      expect(mark(span, const []), same(span));
    });

    test('splits a flat span around the range', () {
      final result = mark(const TextSpan(text: 'hello world'), [
        (start: 6, end: 11, current: false),
      ]);

      expect(pieces(result), [('hello ', null), ('world', match)]);
      expect(result.toPlainText(), 'hello world');
    });

    test('uses the current style for the current match', () {
      final result = mark(const TextSpan(text: 'a b a'), [
        (start: 0, end: 1, current: false),
        (start: 4, end: 5, current: true),
      ]);

      expect(pieces(result), [('a', match), (' b ', null), ('a', current)]);
    });

    test('marks a range that crosses token boundaries', () {
      const span = TextSpan(
        children: [
          TextSpan(text: 'void', style: keyword),
          TextSpan(text: ' main'),
        ],
      );

      final result = mark(span, [(start: 2, end: 6, current: false)]);

      expect(result.toPlainText(), 'void main');
      expect(pieces(result).map((p) => p.$1), ['vo', 'id', ' m', 'ain']);
      // The token keeps its own style on the wrapper; the marked piece adds
      // the background on top of it.
      final token = result.children!.first as TextSpan;
      expect(token.style, keyword);
      expect((token.children![1] as TextSpan).style, match);
    });
  });

  group('highlightCode', () {
    test('returns null without a language', () {
      expect(highlightCode('x', null, brightness: Brightness.light), isNull);
    });

    test('returns null for an unknown language', () {
      expect(
        highlightCode('x', 'nolang', brightness: Brightness.light),
        isNull,
      );
    });

    test('returns null for code over the length limit', () {
      final code = 'a' * (maxHighlightLength + 1);

      expect(highlightCode(code, 'dart', brightness: Brightness.light), isNull);
    });

    test('keeps the code text intact', () {
      const code = 'void main() {\n  print("hi");\n}';

      final span = highlightCode(code, 'dart', brightness: Brightness.dark);

      expect(span!.toPlainText(), code);
    });

    test('never sets a font size, so text scaling needs no re-highlight', () {
      final span = highlightCode(
        'void main() {}',
        'dart',
        brightness: Brightness.light,
      )!;

      var sized = false;
      span.visitChildren((child) {
        if (child.style?.fontSize != null) sized = true;
        return true;
      });
      expect(sized, isFalse);
    });

    test('resolves language aliases', () {
      expect(
        highlightCode('ls -la', 'sh', brightness: Brightness.light),
        isNotNull,
      );
    });
  });
}
