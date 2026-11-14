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
