import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// All element tags in [node]'s subtree, in document order.
Iterable<String> tagsOf(md.Node node) sync* {
  if (node is md.Element) {
    yield node.tag;
    for (final child in node.children ?? const <md.Node>[]) {
      yield* tagsOf(child);
    }
  }
}

void main() {
  group('headings', () {
    test('are extracted with level, text and block index', () {
      final doc = parseMarkdown(fixture('basic.md'));

      expect(doc.headings.map((h) => (h.level, h.text)), [
        (1, 'Basic Document'),
        (2, 'Lists'),
        (2, 'Quote'),
        (3, 'Code'),
        (1, 'Setext Heading'),
        (4, 'Deep styled heading'),
      ]);
      expect(doc.headings.first.blockIndex, 0);
      for (final heading in doc.headings) {
        final node = doc.blocks[heading.blockIndex].node;
        expect(tagsOf(node).first, 'h${heading.level}');
      }
    });

    test('nested in a blockquote point at the enclosing block', () {
      final doc = parseMarkdown('intro\n\n> ## Inside quote\n> text\n');

      expect(doc.headings, hasLength(1));
      expect(doc.headings.single.text, 'Inside quote');
      expect(doc.headings.single.level, 2);
      expect(doc.headings.single.blockIndex, 1);
    });

    test('are empty for a document without headings', () {
      expect(parseMarkdown('just text\n').headings, isEmpty);
    });
  });

  group('blocks', () {
    test('one per top-level node', () {
      final doc = parseMarkdown('# A\n\npara\n\n- x\n- y\n');

      expect(doc.blocks.map((b) => tagsOf(b.node).first), ['h1', 'p', 'ul']);
    });

    test('an empty document has none', () {
      final doc = parseMarkdown('');

      expect(doc.blocks, isEmpty);
      expect(doc.headings, isEmpty);
    });

    test('cannot be modified after parsing', () {
      final doc = parseMarkdown('# A\n');

      expect(
        () => doc.blocks.add(DocBlock(node: md.Text('x'), searchText: 'x')),
        throwsUnsupportedError,
      );
      expect(doc.headings.clear, throwsUnsupportedError);
    });
  });

  group('GFM', () {
    late Set<String> tags;

    setUp(() {
      final doc = parseMarkdown(fixture('gfm.md'));
      tags = {for (final block in doc.blocks) ...tagsOf(block.node)};
    });

    test('tables', () => expect(tags, containsAll(['table', 'th', 'td'])));
    test('task lists', () => expect(tags, contains('input')));
    test('strikethrough', () => expect(tags, contains('del')));
    test('autolinks', () => expect(tags, contains('a')));
    test('fenced code', () => expect(tags, containsAll(['pre', 'code'])));
  });

  group('raw HTML', () {
    test('blocks become literal html code blocks', () {
      const html = "<script>alert('x')</script>";
      final doc = parseMarkdown('before\n\n$html\n\nafter\n');

      expect(doc.blocks, hasLength(3));
      final node = doc.blocks[1].node as md.Element;
      expect(node.tag, 'pre');
      final code = node.children!.single as md.Element;
      expect(code.tag, 'code');
      expect(code.attributes['class'], 'language-html');
      expect(code.textContent, html);
    });

    test('never produces script, iframe or img elements', () {
      final doc = parseMarkdown(fixture('malicious.md'));
      final tags = {for (final block in doc.blocks) ...tagsOf(block.node)};

      expect(tags, isNot(contains('script')));
      expect(tags, isNot(contains('iframe')));
      expect(tags, isNot(contains('b')));
    });

    test('comments are dropped', () {
      final doc = parseMarkdown('<!-- hidden -->\n\nvisible\n');

      expect(doc.blocks, hasLength(1));
      expect(doc.blocks.single.node.textContent, 'visible');
    });
  });

  group('pathological nesting', () {
    test('a block nested deeper than the limit becomes literal text', () {
      final doc = parseMarkdown('${'> ' * 3000}deep text\n\nafter\n');

      expect(doc.blocks, hasLength(2));
      final node = doc.blocks.first.node as md.Element;
      expect(node.tag, 'pre');
      expect(tagsOf(node), ['pre', 'code']);
      expect(node.textContent, contains('deep text'));
      expect(doc.blocks.first.searchText, contains('deep text'));
      expect(tagsOf(doc.blocks[1].node).first, 'p');
    });

    test('deeply nested lists are flattened too', () {
      final markdown = [
        for (var level = 0; level < 300; level++)
          '${'  ' * level}- item $level',
      ].join('\n');

      final node = parseMarkdown(markdown).blocks.single.node as md.Element;

      expect(node.tag, 'pre');
      expect(node.textContent, contains('item 0'));
      expect(node.textContent, contains('item 299'));
    });

    test('nesting within the limit is left alone', () {
      final quotes = parseMarkdown('${'> ' * 20}text\n').blocks.single.node;
      final list = parseMarkdown(
        [
          for (var level = 0; level < 10; level++)
            '${'  ' * level}- item $level',
        ].join('\n'),
      ).blocks.single.node;

      expect(tagsOf(quotes).first, 'blockquote');
      expect(tagsOf(list).first, 'ul');
    });

    test('headings inside a flattened block are not indexed', () {
      final doc = parseMarkdown('${'> ' * 100}# buried\n');

      expect(doc.headings, isEmpty);
    });
  });
}
