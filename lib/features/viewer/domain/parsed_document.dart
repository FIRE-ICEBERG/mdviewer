import 'package:markdown/markdown.dart' as md;

/// A parsed Markdown document: its top-level blocks plus a heading index.
///
/// Built once off the main isolate and never changed afterwards. Rendering
/// reads this model; it knows nothing about widgets.
final class ParsedDocument {
  const new({required this.blocks, required this.headings});

  /// Top-level blocks in document order. Unmodifiable.
  final List<DocBlock> blocks;

  /// Every heading in document order. Unmodifiable.
  final List<DocHeading> headings;
}

/// One top-level block: a paragraph, list, table, code block, and so on.
final class DocBlock {
  const new({required this.node, required this.searchText});

  /// The block's syntax tree. Read-only by convention: never mutate it after
  /// parsing. Derive a new node instead.
  final md.Node node;

  /// The block's text prepared for searching. See `searchTextOf`.
  final String searchText;

  /// 1-6 when the block itself is a heading, otherwise null.
  int? get headingLevel => headingLevelOf(node);
}

/// 1-6 when [node] is an `h1`-`h6` element, otherwise null.
int? headingLevelOf(md.Node node) {
  if (node is! md.Element || node.tag.length != 2 || node.tag[0] != 'h') {
    return null;
  }
  final level = int.tryParse(node.tag[1]);
  return level != null && level >= 1 && level <= 6 ? level : null;
}

/// A table-of-contents entry.
final class DocHeading {
  const new({
    required this.level,
    required this.text,
    required this.blockIndex,
  });

  /// 1 for `#` through 6 for `######`.
  final int level;

  /// Heading text without inline formatting.
  final String text;

  /// Index into [ParsedDocument.blocks] of the block containing the heading.
  final int blockIndex;
}
