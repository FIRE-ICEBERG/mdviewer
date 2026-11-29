import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mdviewer/core/security/link_policy.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/html_converter.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Every element in [node]'s subtree, in document order.
Iterable<md.Element> elementsOf(md.Node node) sync* {
  if (node is md.Element) {
    yield node;
    for (final child in node.children ?? const <md.Node>[]) {
      yield* elementsOf(child);
    }
  }
}

Iterable<md.Element> allElements(ParsedDocument doc) =>
    doc.blocks.expand((b) => elementsOf(b.node));

String allText(ParsedDocument doc) =>
    doc.blocks.map((b) => b.node.textContent).join('\n');

void main() {
  group('basic page', () {
    final doc = parseHtml(fixture('basic.html'));

    test('indexes headings from the body only', () {
      expect(doc.headings.map((h) => (h.level, h.text)), [
        (1, 'Basic HTML Page'),
        (2, 'Intro'),
        (2, 'Lists'),
        (3, 'Code'),
        (3, 'Table'),
      ]);
      expect(allText(doc), isNot(contains('Ignored title')));
      expect(allText(doc), isNot(contains('color: red')));
    });

    test('collapses whitespace and keeps inline formatting', () {
      final paragraph = doc.blocks
          .map((b) => b.node)
          .whereType<md.Element>()
          .firstWhere((e) => e.tag == 'p');

      expect(paragraph.textContent, 'Hello bold and a link.');
      expect(elementsOf(paragraph).map((e) => e.tag), ['p', 'strong', 'a']);
    });

    test('wraps loose text and unwrapped containers in paragraphs', () {
      final texts = doc.blocks.map((b) => b.node.textContent).toList();

      expect(texts, contains('Loose text after a paragraph.'));
      expect(texts, contains('Inside a div.'));
    });

    test('never emits a bare top-level text node', () {
      expect(doc.blocks.map((b) => b.node), everyElement(isA<md.Element>()));
      expect(
        htmlToNodes(fixture('basic.html')),
        everyElement(isA<md.Element>()),
      );
    });

    test('keeps nested lists with their start number', () {
      final ol = allElements(doc).firstWhere((e) => e.tag == 'ol');

      expect(ol.attributes, {'start': '3'});
      expect(ol.textContent, 'Nested');
    });

    test('keeps preformatted code verbatim', () {
      final pre = allElements(doc).firstWhere((e) => e.tag == 'pre');

      expect(pre.children!.single, isA<md.Element>());
      expect(pre.textContent, "void main() {\n  print('hi');\n}");
    });

    test('makes tables rectangular with a header row', () {
      final table = allElements(doc).firstWhere((e) => e.tag == 'table');
      final rows = elementsOf(table).where((e) => e.tag == 'tr').toList();

      expect(
        elementsOf(table).where((e) => e.tag == 'thead').single.textContent,
        'NameValue',
      );
      expect(rows, hasLength(3));
      for (final row in rows) {
        expect(row.children, hasLength(2));
      }
    });

    test('keeps only href, src and alt attributes', () {
      final attributes = {
        for (final e in allElements(doc)) ...e.attributes.keys,
      };

      expect(attributes, {'href', 'src', 'alt', 'start'});
      final img = allElements(doc).firstWhere((e) => e.tag == 'img');
      expect(img.attributes, {'src': 'pic.png', 'alt': 'A picture'});
    });

    test('keeps horizontal rules', () {
      expect(allElements(doc).map((e) => e.tag), contains('hr'));
    });
  });

  group('hostile page', () {
    final doc = parseHtml(fixture('malicious.html'));

    test('drops scripts, styles, embeds and forms with their content', () {
      final text = allText(doc);

      for (final hidden in [
        'alert',
        'secret',
        'noscript text',
        'typed',
        'Send',
      ]) {
        expect(text, isNot(contains(hidden)));
      }
      expect(
        allElements(doc).map((e) => e.tag),
        isNot(anyOf(contains('script'), contains('iframe'))),
      );
    });

    test('strips event handler and style attributes', () {
      for (final element in allElements(doc)) {
        expect(
          element.attributes.keys,
          everyElement(isIn(['href', 'src', 'alt'])),
        );
      }
    });

    test('keeps a javascript: href for the link policy to block', () {
      final link = allElements(doc).firstWhere((e) => e.tag == 'a');

      expect(link.attributes['href'], 'javascript:alert(1)');
      expect(safeLinkUri(link.attributes['href']), isNull);
    });

    test('drops images without a source', () {
      final images = allElements(doc).where((e) => e.tag == 'img').toList();

      expect(images.single.attributes, {'src': 'x.png'});
    });

    test('flattens a nested table into the outer cell', () {
      final tables = allElements(doc).where((e) => e.tag == 'table');

      expect(tables, hasLength(1));
      expect(tables.single.textContent, contains('inner'));
    });

    test('survives thousands of nested elements', () {
      final deep =
          '${'<div><blockquote>' * 5000}deep text'
          '${'</blockquote></div>' * 5000}';

      final nested = parseHtml(deep);

      expect(allText(nested), contains('deep text'));
    });
  });

  test('an empty or body-less input gives an empty document', () {
    expect(parseHtml('').blocks, isEmpty);
    expect(parseHtml('<p>   </p><h2> </h2>').blocks, isEmpty);
  });
}
