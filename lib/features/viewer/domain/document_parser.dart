import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/domain/search.dart';

final _htmlComment = RegExp(r'^\s*<!--[\s\S]*-->\s*$');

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
  if (node is! md.Text) return node;
  final html = node.text.trim();
  if (html.isEmpty || _htmlComment.hasMatch(html)) return null;
  final code = md.Element('code', [md.Text(html)]);
  code.attributes['class'] = 'language-html';
  return md.Element('pre', [code]);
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
