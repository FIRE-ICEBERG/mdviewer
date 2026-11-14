import 'dart:math' as math;

import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

/// One occurrence of a query: a character range in a block's search text.
typedef SearchMatch = ({int blockIndex, int start, int end});

/// Elements whose text must not run into whatever follows them, so that a
/// query cannot match across two list items, table cells or paragraphs.
const _boundaryTags = {
  'p',
  'li',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'td',
  'th',
  'pre',
  'blockquote',
  'br',
};

/// Stands in for a boundary. It cannot be typed into the search field.
const _boundary = '\u0000';

/// The text of [node] as the search sees it: case folded, soft line breaks as
/// spaces, and a boundary character after each of the [_boundaryTags].
///
/// Offsets into this string are what [SearchMatch] and [highlightNode] use.
String searchTextOf(md.Node node) {
  final buffer = StringBuffer();
  void walk(md.Node node) {
    if (node is md.Text) {
      buffer.write(_fold(node.text));
    } else if (node is md.Element) {
      node.children?.forEach(walk);
      if (_boundaryTags.contains(node.tag)) buffer.write(_boundary);
    }
  }

  walk(node);
  return buffer.toString();
}

/// Folds case and line breaks without changing the length, so an offset in
/// the folded text is the same offset in the original.
String _fold(String text) {
  final lower = text.toLowerCase();
  // ponytail: a handful of characters change length when lower-cased (for
  // example U+0130). Text containing one is searched case-sensitively; fold
  // per code point instead if that ever matters.
  return (lower.length == text.length ? lower : text).replaceAll('\n', ' ');
}

/// Finds every non-overlapping, case-insensitive occurrence of [query] in
/// [blocks], in document order. A blank query matches nothing.
List<SearchMatch> findMatches(List<DocBlock> blocks, String query) {
  final needle = _fold(query.trim());
  if (needle.isEmpty) return const [];
  final matches = <SearchMatch>[];
  for (var index = 0; index < blocks.length; index++) {
    final haystack = blocks[index].searchText;
    var start = haystack.indexOf(needle);
    while (start >= 0) {
      final end = start + needle.length;
      matches.add((blockIndex: index, start: start, end: end));
      start = haystack.indexOf(needle, end);
    }
  }
  return matches;
}

/// Returns a copy of [node] in which the text covered by [matches] is wrapped
/// in `mark` elements, and [current] in a `mark-current` element.
///
/// [node] itself is not modified. [matches] must be this block's matches in
/// ascending order.
md.Node highlightNode(
  md.Node node,
  List<SearchMatch> matches, {
  SearchMatch? current,
}) {
  // Mirrors the traversal in searchTextOf so offsets line up.
  var offset = 0;

  List<md.Node> splitText(md.Text text) {
    final start = offset;
    final end = offset += text.text.length;
    final parts = <md.Node>[];
    var cursor = start;
    for (final match in matches) {
      if (match.end <= cursor || match.start >= end) continue;
      final from = math.max(match.start, cursor);
      final to = math.min(match.end, end);
      if (from > cursor) {
        parts.add(md.Text(text.text.substring(cursor - start, from - start)));
      }
      parts.add(
        md.Element(match == current ? 'mark-current' : 'mark', [
          md.Text(text.text.substring(from - start, to - start)),
        ]),
      );
      cursor = to;
    }
    if (parts.isEmpty) return [text];
    if (cursor < end) parts.add(md.Text(text.text.substring(cursor - start)));
    return parts;
  }

  List<md.Node> copy(md.Node node) {
    if (node is md.Text) return splitText(node);
    if (node is! md.Element) return [node];
    final children = node.children;
    final element = children == null
        ? md.Element.empty(node.tag)
        : md.Element(node.tag, [for (final child in children) ...copy(child)]);
    element.attributes.addAll(node.attributes);
    element
      ..generatedId = node.generatedId
      ..footnoteLabel = node.footnoteLabel;
    if (_boundaryTags.contains(node.tag)) offset++;
    return [element];
  }

  return copy(node).single;
}

/// The matches inside one block, and which of them is the current one.
typedef BlockHighlights = ({List<SearchMatch> matches, SearchMatch? current});

/// Result of an in-document search plus the reader's position in it.
final class SearchState {
  new({this.query = '', this.matches = const [], this.currentIndex = -1})
    : _byBlock = _groupByBlock(matches);

  new _(this.query, this.matches, this.currentIndex, this._byBlock);

  static final SearchState empty = SearchState();

  final String query;

  /// Every match in document order.
  final List<SearchMatch> matches;

  /// Index into [matches] of the match the reader is on, or -1.
  final int currentIndex;

  final Map<int, List<SearchMatch>> _byBlock;

  SearchMatch? get current => currentIndex < 0 ? null : matches[currentIndex];

  /// What block [blockIndex] has to highlight, or null if it has no match.
  ///
  /// The list is the same instance until a new search runs, so two results
  /// for an uninvolved block compare equal and that block is not rebuilt
  /// when the reader steps through matches.
  BlockHighlights? highlightsFor(int blockIndex) {
    final blockMatches = _byBlock[blockIndex];
    if (blockMatches == null) return null;
    final current = this.current;
    return (
      matches: blockMatches,
      current: current?.blockIndex == blockIndex ? current : null,
    );
  }

  /// The same result with the reader moved to match [index].
  SearchState withCurrent(int index) =>
      SearchState._(query, matches, index, _byBlock);

  static Map<int, List<SearchMatch>> _groupByBlock(List<SearchMatch> matches) {
    final byBlock = <int, List<SearchMatch>>{};
    for (final match in matches) {
      (byBlock[match.blockIndex] ??= []).add(match);
    }
    return byBlock;
  }
}
