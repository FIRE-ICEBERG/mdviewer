import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:markdown/markdown.dart' as md;

/// Converts an HTML page into the same node tree the Markdown parser builds,
/// so it renders natively like any other document. Nothing is rendered as
/// HTML.
///
/// Only a whitelist of structural tags survives. Scripts, styles, embeds and
/// forms are dropped with their content, unknown tags are unwrapped, and
/// every attribute except `href`, `src`, `alt` and a list's `start` is
/// discarded. Links and images then go through the same link and image
/// policies as Markdown.
///
/// Every node returned is an [md.Element]: a bare top-level [md.Text] would
/// be shown as raw HTML by the parser.
///
/// ponytail: bytes are always decoded as UTF-8, so a page declaring another
/// charset reads garbled; sniff `<meta charset>` if that comes up. CSS is
/// ignored by design, so a layout-heavy page reads as plain text flow.
List<md.Node> htmlToNodes(String source) {
  final body = html_parser.parse(source).body;
  return body == null ? const [] : _blocks(body.nodes, 0);
}

/// Deepest element nesting the converter recurses into. Anything deeper
/// becomes plain text, so a hostile page cannot overflow the stack. Deep
/// output is shown as text again later by the parser's own depth limit.
const int _maxWalkDepth = 200;

const _dropped = {
  'script', 'style', 'template', 'noscript', 'iframe', 'frame', 'object', //
  'embed', 'svg', 'math', 'form', 'input', 'button', 'select', 'textarea',
  'canvas', 'video', 'audio', 'head', 'title', 'meta', 'link',
};

/// Unknown tags that act as paragraph boundaries when unwrapped.
const _containers = {
  'div', 'section', 'article', 'main', 'header', 'footer', 'nav', 'aside', //
  'figure', 'figcaption', 'details', 'summary', 'dl', 'dt', 'dd', 'address',
  'center', 'body', 'html', 'fieldset', 'caption', 'li', 'tr', 'td', 'th',
};

const _inlineRenames = {
  'em': 'em',
  'i': 'em',
  'cite': 'em',
  'strong': 'strong',
  'b': 'strong',
  'del': 'del',
  's': 'del',
  'strike': 'del',
};

final _whitespace = RegExp(r'\s+');

List<md.Node> _blocks(List<dom.Node> nodes, int depth) {
  final out = <md.Node>[];
  var inline = <md.Node>[];
  void flush() {
    final paragraph = _withText('p', inline);
    if (paragraph != null) out.add(paragraph);
    inline = [];
  }

  for (final node in nodes) {
    if (node is dom.Text) {
      inline.add(md.Text(_collapse(node.data)));
      continue;
    }
    if (node is! dom.Element) continue;
    final tag = node.localName ?? '';
    if (_dropped.contains(tag)) continue;
    if (depth >= _maxWalkDepth) {
      flush();
      final text = _textOf(node).replaceAll(_whitespace, ' ').trim();
      if (text.isNotEmpty) out.add(md.Element('p', [md.Text(text)]));
      continue;
    }
    final block = switch (tag) {
      'h1' ||
      'h2' ||
      'h3' ||
      'h4' ||
      'h5' ||
      'h6' ||
      'p' => _withText(tag, _inlines(node.nodes, depth + 1)),
      'pre' => _pre(node),
      'blockquote' => _nonEmpty('blockquote', _blocks(node.nodes, depth + 1)),
      'ul' || 'ol' => _list(node, depth + 1),
      'table' => _table(node, depth + 1),
      'hr' => md.Element.empty('hr'),
      _ => null,
    };
    if (block != null) {
      flush();
      out.add(block);
    } else if (_containers.contains(tag)) {
      flush();
      out.addAll(_blocks(node.nodes, depth + 1));
    } else if (!_isBlockTag(tag)) {
      inline.addAll(_inline(node, depth + 1));
    }
  }
  flush();
  return out;
}

/// Whether [tag] is a kept block tag that converted to nothing, such as an
/// empty paragraph, and so must not be read as inline content instead.
bool _isBlockTag(String tag) => const {
  'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'p', 'pre', 'blockquote', 'ul', 'ol', //
  'table', 'hr',
}.contains(tag);

List<md.Node> _inlines(List<dom.Node> nodes, int depth) => [
  for (final node in nodes) ..._inline(node, depth),
];

List<md.Node> _inline(dom.Node node, int depth) {
  if (node is dom.Text) return [md.Text(_collapse(node.data))];
  if (node is! dom.Element) return const [];
  final tag = node.localName ?? '';
  if (_dropped.contains(tag)) return const [];
  if (depth >= _maxWalkDepth) return [md.Text(_collapse(_textOf(node)))];
  final children = _inlines(node.nodes, depth + 1);
  final renamed = _inlineRenames[tag];
  switch (tag) {
    case _ when renamed != null:
      return [md.Element(renamed, children)];
    case 'code' || 'kbd' || 'samp' || 'tt':
      return [md.Element.text('code', _collapse(_textOf(node)))];
    case 'a':
      final href = node.attributes['href'];
      if (href == null) return children;
      return [md.Element('a', children)..attributes['href'] = href];
    case 'img':
      final src = node.attributes['src'];
      if (src == null || src.trim().isEmpty) return const [];
      final alt = node.attributes['alt'];
      return [
        md.Element.empty('img')
          ..attributes['src'] = src
          ..attributes.addAll({'alt': ?alt}),
      ];
    case 'br':
      return [md.Element.empty('br')];
    default:
      // Unknown inline tags are unwrapped. Block tags inside inline content
      // are flattened, with a space so their words do not run together.
      return _containers.contains(tag) || _isBlockTag(tag)
          ? [md.Text(' '), ...children, md.Text(' ')]
          : children;
  }
}

md.Element _pre(dom.Element node) {
  var text = _textOf(node);
  if (text.endsWith('\n')) text = text.substring(0, text.length - 1);
  return md.Element('pre', [md.Element.text('code', text)]);
}

md.Element? _list(dom.Element node, int depth) {
  final items = <md.Node>[
    for (final child in node.children)
      if (child.localName == 'li')
        md.Element('li', [
          // Paragraphs unwrapped, as in a tight Markdown list.
          for (final block in _blocks(child.nodes, depth + 1))
            if (block is md.Element && block.tag == 'p')
              ...block.children!
            else
              block,
        ]),
  ];
  if (items.isEmpty) return null;
  final list = md.Element(node.localName!, items);
  final start = int.tryParse(node.attributes['start'] ?? '');
  if (node.localName == 'ol' && start != null) {
    list.attributes['start'] = '$start';
  }
  return list;
}

/// A rectangular table whose cells hold inline content only: the renderer
/// supports neither nested tables nor rows of different lengths.
md.Element? _table(dom.Element node, int depth) {
  final rows = <(List<dom.Element>, bool)>[];
  for (final section in node.children) {
    final isHead = section.localName == 'thead';
    final sectionRows = section.localName == 'tr'
        ? [section]
        : const {'thead', 'tbody', 'tfoot'}.contains(section.localName)
        ? section.children.where((r) => r.localName == 'tr')
        : const <dom.Element>[];
    for (final row in sectionRows) {
      final cells = row.children
          .where((c) => c.localName == 'td' || c.localName == 'th')
          .toList();
      if (cells.isNotEmpty) rows.add((cells, isHead));
    }
  }
  if (rows.isEmpty) return null;
  final width = rows.map((r) => r.$1.length).reduce((a, b) => a > b ? a : b);
  // A first row in <thead>, or made only of <th>, is the header.
  final (firstCells, firstInHead) = rows.first;
  final hasHeader = firstInHead || firstCells.every((c) => c.localName == 'th');

  md.Element row(List<dom.Element> cells, String cellTag) => md.Element('tr', [
    for (var i = 0; i < width; i++)
      md.Element(cellTag, [
        if (i < cells.length) ..._cell(cells[i], depth + 1),
        md.Text(''),
      ]),
  ]);

  return md.Element('table', [
    if (hasHeader) md.Element('thead', [row(firstCells, 'th')]),
    md.Element('tbody', [
      for (final (cells, _) in rows.skip(hasHeader ? 1 : 0)) row(cells, 'td'),
    ]),
  ]);
}

/// Inline content only: a nested table or list is flattened to its text by
/// [_inline].
List<md.Node> _cell(dom.Element cell, int depth) =>
    _trimmed(_inlines(cell.nodes, depth));

/// An element with [children], or null when it would show no text or image.
md.Element? _withText(String tag, List<md.Node> children) {
  final trimmed = _trimmed(children);
  final hasContent = trimmed.any(
    (n) => n is md.Element || n.textContent.trim().isNotEmpty,
  );
  return hasContent ? md.Element(tag, trimmed) : null;
}

md.Element? _nonEmpty(String tag, List<md.Node> children) =>
    children.isEmpty ? null : md.Element(tag, children);

/// [nodes] with whitespace trimmed at both ends and doubled spaces between
/// adjacent text pieces removed.
List<md.Node> _trimmed(List<md.Node> nodes) {
  final out = <md.Node>[];
  var lastEndsInSpace = true;
  for (final node in nodes) {
    if (node is md.Text) {
      var text = node.text;
      if (lastEndsInSpace) text = text.trimLeft();
      if (text.isEmpty) continue;
      out.add(md.Text(text));
      lastEndsInSpace = text.endsWith(' ');
    } else {
      out.add(node);
      lastEndsInSpace = node is md.Element && node.tag == 'br';
    }
  }
  while (out.isNotEmpty && out.last is md.Text) {
    final text = (out.last as md.Text).text.trimRight();
    if (text.isNotEmpty) {
      out.last = md.Text(text);
      break;
    }
    out.removeLast();
  }
  return out;
}

String _collapse(String text) => text.replaceAll(_whitespace, ' ');

/// The text under [root], skipping dropped tags. Walks with an explicit
/// stack, because the tree may be too deep to recurse into.
String _textOf(dom.Node root) {
  final buffer = StringBuffer();
  final stack = [root];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    if (node is dom.Text) {
      buffer.write(node.data);
    } else if (node is! dom.Element || !_dropped.contains(node.localName)) {
      stack.addAll(node.nodes.reversed);
    }
  }
  return buffer.toString();
}
