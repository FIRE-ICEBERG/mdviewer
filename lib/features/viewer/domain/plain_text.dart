import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

/// Elements that start and end a line of their own.
const _lineTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'li',
  'ul',
  'ol',
  'pre',
  'blockquote',
  'table',
  'thead',
  'tbody',
  'tr',
};

/// The whole text of [document] as the reader sees it, for copying.
///
/// Blocks are separated by a blank line; list items, headings and table rows
/// go on lines of their own, and table cells are separated by tabs. Code
/// blocks keep their lines. Images and rules add no text.
String documentPlainText(ParsedDocument document) =>
    [for (final block in document.blocks) _plainText(block.node)]
        .where((text) => text.isNotEmpty)
        .join('\n\n');

/// Recursion is bounded: the parser turns blocks deeper than its depth
/// limit into code blocks.
String _plainText(md.Node root) {
  final buffer = StringBuffer();
  var lineStart = true;
  void write(String text) {
    if (text.isEmpty) return;
    buffer.write(text);
    lineStart = text.endsWith('\n');
  }

  void newLine() {
    if (!lineStart) write('\n');
  }

  void walk(md.Node node) {
    switch (node) {
      case md.Text(:final text):
        write(text);
      case md.Element(tag: 'br'):
        write('\n');
      case md.Element(tag: 'tr', :final children):
        newLine();
        final cells = children ?? const <md.Node>[];
        for (var i = 0; i < cells.length; i++) {
          if (i > 0) write('\t');
          walk(cells[i]);
        }
        newLine();
      case md.Element(:final tag, :final children):
        final line = _lineTags.contains(tag);
        if (line) newLine();
        children?.forEach(walk);
        if (line) newLine();
    }
  }

  walk(root);
  return buffer.toString().replaceAll(_outerNewLines, '');
}

final _outerNewLines = RegExp(r'^\n+|\n+$');
