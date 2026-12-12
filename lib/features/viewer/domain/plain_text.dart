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
/// go on lines of their own, and table cells are separated by tabs. List
/// items keep their bullet, number or checkbox, and nested lists are
/// indented under the text of their item. Code blocks keep their lines.
/// Images and rules add no text.
String documentPlainText(ParsedDocument document) =>
    [for (final block in document.blocks) _plainText(block.node)]
        .where((text) => text.isNotEmpty)
        .join('\n\n');

/// Recursion is bounded: the parser turns blocks deeper than its depth
/// limit into code blocks.
String _plainText(md.Node root) {
  final buffer = StringBuffer();
  var lineStart = true;

  /// Only a list marker is on the current line: a block inside the item
  /// starts on that line, not on the next.
  var markerOnly = false;

  /// Written before every line inside a list item, under its text.
  var indent = '';

  void write(String text) {
    for (final part in text.split(_lineBreak)) {
      if (part.isEmpty) continue;
      if (part == '\n') {
        buffer.write('\n');
        lineStart = true;
        markerOnly = false;
        continue;
      }
      if (lineStart) buffer.write(indent);
      buffer.write(part);
      lineStart = false;
      markerOnly = false;
    }
  }

  void newLine() {
    if (!lineStart && !markerOnly) write('\n');
  }

  void walk(md.Node node) {
    switch (node) {
      case md.Text(:final text):
        write(text);
      case md.Element(tag: 'br'):
        write('\n');
      case md.Element(tag: 'input', :final attributes):
        write(attributes['checked'] == 'true' ? '[x] ' : '[ ] ');
      case md.Element(tag: 'tr', :final children):
        newLine();
        final cells = children ?? const <md.Node>[];
        for (var i = 0; i < cells.length; i++) {
          if (i > 0) write('\t');
          walk(cells[i]);
        }
        newLine();
      case md.Element(tag: final tag && ('ul' || 'ol'), :final attributes):
        newLine();
        var number = int.tryParse(attributes['start'] ?? '') ?? 1;
        for (final item in node.children ?? const <md.Node>[]) {
          final marker = tag == 'ol' ? '${number++}. ' : '- ';
          newLine();
          write(marker);
          markerOnly = true;
          final outer = indent;
          indent = '$outer${' ' * marker.length}';
          if (item is md.Element) item.children?.forEach(walk);
          indent = outer;
          // An empty item ends its line too.
          markerOnly = false;
          newLine();
        }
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

/// Splits text into lines, keeping each line break as a part of its own.
final _lineBreak = RegExp(r'(?=\n)|(?<=\n)');

final _outerNewLines = RegExp(r'^\n+|\n+$');
