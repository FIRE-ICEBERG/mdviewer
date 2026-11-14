import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';

final _htmlComment = RegExp(r'^\s*<!--[\s\S]*-->\s*$');

/// Deepest element nesting a block may have and still render as rich text.
///
/// Every level of nesting becomes nested widgets. A hostile file with
/// thousands of nested quotes or lists would overflow the stack during
/// layout, so anything deeper is shown as literal text instead. Fifteen
/// levels of nested lists still fit.
const int maxBlockDepth = 32;

/// Parses Markdown [source] into the immutable document model.
///
/// Pure and synchronous, so it can run on a background isolate.
ParsedDocument parseMarkdown(String source) {
  final nodes = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  ).parse(source);

  final blocks = <DocBlock>[];
  final headings = <DocHeading>[];
  for (final node in nodes) {
    final blockNode = _blockNode(node);
    if (blockNode == null) continue;
    _collectHeadings(blockNode, blocks.length, headings);
    blocks.add(DocBlock(node: blockNode, searchText: searchTextOf(blockNode)));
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
