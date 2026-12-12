import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/plain_text.dart';

void main() {
  String plain(String markdown) => documentPlainText(parseMarkdown(markdown));

  test('blocks are separated by a blank line', () {
    expect(plain('# Title\n\nalpha\n\nbeta\n'), 'Title\n\nalpha\n\nbeta');
  });

  test('keeps the text of inline formatting and links', () {
    expect(
      plain('some **bold**, `code` and [a link](https://example.com)\n'),
      'some bold, code and a link',
    );
  });

  test('a soft wrap is a space and a hard break a new line', () {
    expect(plain('alpha\nbeta  \ngamma\n'), 'alpha beta\ngamma');
  });

  test('list items go on their own lines, nested ones too', () {
    expect(
      plain('- one\n- two\n  - inner\n- three\n'),
      'one\ntwo\ninner\nthree',
    );
    expect(plain('1. one\n\n2. two\n'), 'one\ntwo');
  });

  test('code blocks keep their lines and indentation', () {
    expect(
      plain('```\nalpha\n   beta\n```\n\nafter\n'),
      'alpha\n   beta\n\nafter',
    );
  });

  test('table cells are separated by tabs, rows by new lines', () {
    expect(
      plain('| a | b |\n|---|---|\n| 1 | 2 |\n| 3 | 4 |\n'),
      'a\tb\n1\t2\n3\t4',
    );
  });

  test('blockquotes keep their paragraphs apart', () {
    expect(plain('> first\n>\n> second\n'), 'first\nsecond');
  });

  test('images and rules add no text', () {
    expect(
      plain('before\n\n![alt](a.png)\n\n---\n\nafter\n'),
      'before\n\nafter',
    );
  });

  test('covers every block of a long document', () {
    final text = plain([for (var i = 0; i < 200; i++) 'para$i'].join('\n\n'));
    expect(text, startsWith('para0\n\npara1\n\n'));
    expect(text, endsWith('para198\n\npara199'));
  });

  test('an HTML document reads the same way', () {
    expect(
      documentPlainText(parseHtml('<h1>Title</h1><p>alpha <b>beta</b></p>')),
      'Title\n\nalpha beta',
    );
  });
}
