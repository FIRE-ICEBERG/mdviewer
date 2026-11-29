import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/html_converter.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';

final _htmlComment = RegExp(r'^\s*<!--[\s\S]*-->\s*$');

/// How the renderer joins wrapped lines outside code blocks.
final _softBreak = RegExp(r' ?\n *');

/// Deepest element nesting a block may have and still render as rich text.
///
/// Every level of nesting becomes nested widgets. A hostile file with
/// thousands of nested quotes or lists would overflow the stack during
/// layout, so anything deeper is shown as literal text instead. Fifteen
/// levels of nested lists still fit.
const int maxBlockDepth = 32;

/// Most list items or table rows in one block. Longer lists and tables are
/// split into several blocks, because a block is built and laid out as a
/// whole: one list of 10,000 items would be one slow frame.
const int maxItemsPerBlock = 100;

/// Rough size at which a paragraph is split, at a line break. Matters for
/// plain text files, which often have no blank lines at all.
const int maxParagraphChars = 2000;

/// Parses Markdown [source] into the immutable document model.
///
/// Pure and synchronous, so it can run on a background isolate.
ParsedDocument parseMarkdown(String source) => _buildDocument(
  md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  ).parse(source),
);

/// Converts an HTML page into the immutable document model. See
/// [htmlToNodes] for what is kept.
///
/// Pure and synchronous, so it can run on a background isolate.
ParsedDocument parseHtml(String source) => _buildDocument(htmlToNodes(source));

ParsedDocument _buildDocument(List<md.Node> nodes) {
  final blocks = <DocBlock>[];
  final headings = <DocHeading>[];
  for (final node in nodes) {
    final blockNode = _blockNode(node);
    if (blockNode == null) continue;
    for (final piece in _split(blockNode)) {
      // After splitting: a long paragraph is split at its line breaks.
      if (piece is md.Element) _collapseSoftBreaks(piece);
      _collectHeadings(piece, blocks.length, headings);
      blocks.add(DocBlock(node: piece, searchText: searchTextOf(piece)));
    }
  }
  return ParsedDocument(
    blocks: List.unmodifiable(blocks),
    headings: List.unmodifiable(headings),
  );
}

/// The parser emits a raw HTML block as a bare top-level text node. HTML is
/// never rendered, so show it literally as an `html` code block and drop
/// comments, which are invisible by nature.
md.Node? _blockNode(md.Node node) {
  if (node is! md.Text) {
    return _isDeeperThan(node, maxBlockDepth)
        ? _codeBlock(_textOf(node))
        : node;
  }
  final html = node.text.trim();
  if (html.isEmpty || _htmlComment.hasMatch(html)) return null;
  return _codeBlock(html, language: 'html');
}

/// Joins wrapped lines in place the way the renderer shows them, so that the
/// search text is the text the reader sees. Code blocks keep their lines.
///
/// Recursion is bounded: blocks deeper than [maxBlockDepth] are already code.
void _collapseSoftBreaks(md.Element element) {
  final children = element.children;
  if (element.tag == 'pre' || children == null) return;
  for (var i = 0; i < children.length; i++) {
    switch (children[i]) {
      case md.Text(:final text):
        children[i] = md.Text(text.replaceAll(_softBreak, ' '));
      case final md.Element child:
        _collapseSoftBreaks(child);
    }
  }
}

/// Splits an oversized list, table or paragraph into several blocks.
List<md.Node> _split(md.Node node) {
  if (node is! md.Element) return [node];
  final children = node.children ?? const <md.Node>[];
  switch (node.tag) {
    case 'ul' || 'ol' when children.length > maxItemsPerBlock:
      final first = int.tryParse(node.attributes['start'] ?? '') ?? 1;
      return [
        for (var i = 0; i < children.length; i += maxItemsPerBlock)
          _element(
            node.tag,
            children.sublist(i, _end(i, children.length)),
            attributes: {
              ...node.attributes,
              if (node.tag == 'ol' && first + i != 1) 'start': '${first + i}',
            },
          ),
      ];
    case 'table':
      final sections = children.whereType<md.Element>();
      final head = sections.where((c) => c.tag == 'thead');
      final body = sections.where((c) => c.tag == 'tbody');
      final rows = body.isEmpty
          ? const <md.Node>[]
          : body.first.children ?? const <md.Node>[];
      if (rows.length <= maxItemsPerBlock) return [node];
      return [
        for (var i = 0; i < rows.length; i += maxItemsPerBlock)
          _element('table', [
            ...head,
            _element('tbody', rows.sublist(i, _end(i, rows.length))),
          ], attributes: node.attributes),
      ];
    case 'p' when node.textContent.length > maxParagraphChars:
      return _splitParagraph(node);
    default:
      return [node];
  }
}

int _end(int start, int length) =>
    start + maxItemsPerBlock < length ? start + maxItemsPerBlock : length;

md.Element _element(
  String tag,
  List<md.Node> children, {
  Map<String, String> attributes = const {},
}) => md.Element(tag, children)..attributes.addAll(attributes);

/// Cuts a paragraph into pieces of about [maxParagraphChars], only at line
/// breaks inside its text, so no word or inline element is split.
List<md.Node> _splitParagraph(md.Element paragraph) {
  final pieces = <md.Node>[];
  var current = <md.Node>[];
  var size = 0;
  void flush() {
    if (current.isNotEmpty) pieces.add(_element('p', current));
    current = [];
    size = 0;
  }

  for (final child in paragraph.children ?? const <md.Node>[]) {
    if (child is! md.Text || !child.text.contains('\n')) {
      current.add(child);
      size += child.textContent.length;
      continue;
    }
    final lines = child.text.split('\n');
    final buffer = StringBuffer();
    for (var i = 0; i < lines.length; i++) {
      final last = i == lines.length - 1;
      buffer.write(last ? lines[i] : '${lines[i]}\n');
      size += lines[i].length + 1;
      if (!last && size >= maxParagraphChars) {
        current.add(md.Text(buffer.toString().trimRight()));
        buffer.clear();
        flush();
      }
    }
    if (buffer.isNotEmpty) current.add(md.Text(buffer.toString()));
  }
  flush();
  return pieces;
}

md.Element _codeBlock(String text, {String? language}) {
  final code = md.Element('code', [md.Text(text)]);
  if (language != null) code.attributes['class'] = 'language-$language';
  return md.Element('pre', [code]);
}

// Both walks use an explicit stack: recursing into a tree that is too deep
// is exactly what they exist to avoid.

bool _isDeeperThan(md.Node root, int limit) {
  final stack = [(root, 1)];
  while (stack.isNotEmpty) {
    final (node, depth) = stack.removeLast();
    if (depth > limit) return true;
    if (node is md.Element) {
      for (final child in node.children ?? const <md.Node>[]) {
        stack.add((child, depth + 1));
      }
    }
  }
  return false;
}

/// The text nodes under [root], one per line, in document order.
String _textOf(md.Node root) {
  final lines = <String>[];
  final stack = [root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    if (node is md.Text) {
      lines.add(node.text);
    } else if (node is md.Element) {
      stack.addAll((node.children ?? const <md.Node>[]).reversed);
    }
  }
  return lines.join('\n');
}

void _collectHeadings(md.Node node, int blockIndex, List<DocHeading> out) {
  if (node is! md.Element) return;
  final level = headingLevelOf(node);
  if (level != null) {
    out.add(
      DocHeading(
        level: level,
        text: node.textContent.trim(),
        blockIndex: blockIndex,
      ),
    );
    return;
  }
  for (final child in node.children ?? const <md.Node>[]) {
    _collectHeadings(child, blockIndex, out);
  }
}
