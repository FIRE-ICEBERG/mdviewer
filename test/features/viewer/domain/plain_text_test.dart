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

  test('bulleted items keep a marker, nested ones an indent too', () {
    expect(
      plain('- one\n- two\n  - inner\n- three\n'),
      '- one\n- two\n  - inner\n- three',
    );
  });

  test('numbered items keep their numbers, from the list start', () {
    expect(plain('1. one\n\n2. two\n'), '1. one\n2. two');
    expect(plain('3. three\n4. four\n'), '3. three\n4. four');
  });

  test('a nested list is indented under the text of its item', () {
    expect(
      plain('1. one\n   - inner\n   - more\n2. two\n'),
      '1. one\n   - inner\n   - more\n2. two',
    );
  });

  test('a code block in a list item keeps the indent on every line', () {
    expect(plain('- item\n\n  ```\n  a\n  b\n  ```\n'), '- item\n  a\n  b');
  });

  test('task items show whether they are done', () {
    expect(plain('- [ ] open\n- [x] done\n'), '- [ ] open\n- [x] done');
  });

  test('an empty item keeps a line of its own', () {
    expect(plain('-\n- b\n'), '- \n- b');
  });

  test('an item that starts with a nested list keeps both markers', () {
    expect(plain('- - inner\n'), '- - inner');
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
