import 'dart:math' as math;
import 'dart:ui' show Brightness;

import 'package:flutter/painting.dart';
import 'package:re_highlight/languages/all.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/github-dark.dart';
import 'package:re_highlight/styles/github.dart';

/// Longest code block that gets syntax highlighting.
///
/// Highlighting runs on the UI thread when a block first scrolls into view,
/// so very long blocks render as plain text instead of dropping frames.
const int maxHighlightLength = 20000;

final Highlight _highlight = Highlight()
  ..registerLanguages(builtinAllLanguages);

/// Returns [code] as colored spans, or null when it should stay plain text:
/// no language given, a language the highlighter does not know, or a block
/// longer than [maxHighlightLength].
///
/// The spans carry colors and font styles only, never a font size, so the
/// result stays valid when the reader changes the text size.
TextSpan? highlightCode(
  String code,
  String? language, {
  required Brightness brightness,
}) {
  if (language == null || code.length > maxHighlightLength) return null;
  if (_highlight.getLanguage(language) == null) return null;
  final renderer = TextSpanRenderer(
    null,
    brightness == Brightness.dark ? githubDarkTheme : githubTheme,
  );
  _highlight.highlight(code: code, language: language).render(renderer);
  return renderer.span;
}

/// A character range of a code block to mark as a search match.
typedef CodeHighlight = ({int start, int end, bool current});

/// Returns [span] with [style] (or [currentStyle]) layered over the characters
/// covered by [highlights], keeping the syntax colors underneath.
///
/// [highlights] must be in ascending order. Offsets count characters of the
/// span's plain text.
TextSpan markRanges(
  TextSpan span,
  List<CodeHighlight> highlights, {
  required TextStyle style,
  required TextStyle currentStyle,
}) {
  if (highlights.isEmpty) return span;
  var offset = 0;

  InlineSpan visit(InlineSpan node) {
    if (node is! TextSpan) return node;
    final text = node.text;
    final pieces = <InlineSpan>[];
    if (text != null) {
      final start = offset;
      final end = offset += text.length;
      var cursor = start;
      for (final highlight in highlights) {
        if (highlight.end <= cursor || highlight.start >= end) continue;
        final from = math.max(highlight.start, cursor);
        final to = math.min(highlight.end, end);
        if (from > cursor) {
          pieces.add(
            TextSpan(text: text.substring(cursor - start, from - start)),
          );
        }
        pieces.add(
          TextSpan(
            text: text.substring(from - start, to - start),
            style: highlight.current ? currentStyle : style,
          ),
        );
        cursor = to;
      }
      if (pieces.isNotEmpty && cursor < end) {
        pieces.add(TextSpan(text: text.substring(cursor - start)));
      }
    }
    final children = node.children?.map(visit).toList();
    if (pieces.isEmpty) {
      return TextSpan(text: text, style: node.style, children: children);
    }
    return TextSpan(style: node.style, children: [...pieces, ...?children]);
  }

  return visit(span) as TextSpan;
}
