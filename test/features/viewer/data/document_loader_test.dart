import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/document_loader.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('mdviewer_test'));
  tearDown(() => tmp.deleteSync(recursive: true));

  File tempFile(String name, List<int> bytes) =>
      File('${tmp.path}/$name')..writeAsBytesSync(bytes);

  ParsedDocument expectOk(Result<ParsedDocument> result) {
    expect(result, isA<Ok<ParsedDocument>>());
    return (result as Ok<ParsedDocument>).value;
  }

  test('loads and parses a file', () async {
    final doc = expectOk(await loadDocument('test/fixtures/basic.md'));

    expect(doc.headings.first.text, 'Basic Document');
  });

  test('converts an HTML file when asked to', () async {
    final doc = expectOk(
      await loadDocument('test/fixtures/basic.html', html: true),
    );

    expect(doc.headings.first.text, 'Basic HTML Page');
  });

  group('size limit', () {
    test('is 10 MB', () => expect(maxDocumentBytes, 10 * 1024 * 1024));

    test('rejects a file over the limit', () async {
      final file = File('${tmp.path}/huge.md');
      // Sparse file: no need to write 10 MB of real data.
      file.openSync(mode: FileMode.write)
        ..truncateSync(maxDocumentBytes + 1)
        ..closeSync();

      final result = await loadDocument(file.path);

      expect(result, isA<Err<ParsedDocument>>());
      final failure = (result as Err<ParsedDocument>).failure;
      expect(
        failure,
        isA<FileTooLarge>()
            .having((f) => f.sizeBytes, 'sizeBytes', maxDocumentBytes + 1)
            .having((f) => f.limitBytes, 'limitBytes', maxDocumentBytes),
      );
    });

    test('accepts a file exactly at the limit', () async {
      final file = tempFile('edge.md', '# 12345678'.codeUnits);

      final result = await loadDocument(file.path, maxBytes: 10);

      expect(expectOk(result).headings.single.text, '12345678');
    });

    test('rejects a file one byte over a custom limit', () async {
      final file = tempFile('edge.md', '# 12345678'.codeUnits);

      final result = await loadDocument(file.path, maxBytes: 9);

      expect(result, isA<Err<ParsedDocument>>());
    });
  });

  group('encoding', () {
    test('malformed UTF-8 becomes replacement characters', () async {
      final doc = expectOk(
        await loadDocument('test/fixtures/broken_encoding.md'),
      );

      expect(doc.headings.single.text, 'Broken �� Encoding');
      expect(doc.blocks, hasLength(3));
      expect(doc.blocks[1].node.textContent, contains('�'));
    });

    test('a UTF-8 BOM is ignored', () async {
      final file = tempFile('bom.md', [
        0xEF,
        0xBB,
        0xBF,
        ...'# Title'.codeUnits,
      ]);

      final doc = expectOk(await loadDocument(file.path));

      expect(doc.headings.single.level, 1);
      expect(doc.headings.single.text, 'Title');
    });

    test('CRLF line endings parse like LF', () async {
      final file = tempFile('crlf.md', '# A\r\n\r\ntext\r\n'.codeUnits);

      final doc = expectOk(await loadDocument(file.path));

      expect(doc.blocks, hasLength(2));
    });
  });

  test('a cancelled load stops instead of waiting for the parse', () async {
    // Deeply nested lists take the parser many seconds.
    final hostile = tempFile('hostile.md', [
      for (var i = 0; i < 1500; i++) ...'${'  ' * i}- x\n'.codeUnits,
    ]);
    final stopwatch = Stopwatch()..start();

    await expectLater(
      loadDocument(hostile.path, cancel: Future<void>.value()),
      throwsStateError,
    );
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('a missing file is reported as unreadable', () async {
    final result = await loadDocument('${tmp.path}/nope.md');

    expect(result, isA<Err<ParsedDocument>>());
    expect((result as Err<ParsedDocument>).failure, isA<FileUnreadable>());
  });

  test('a directory is reported as unreadable', () async {
    final result = await loadDocument(tmp.path);

    expect((result as Err<ParsedDocument>).failure, isA<FileUnreadable>());
  });

  test('the large fixture parses into thousands of blocks', () async {
    final doc = expectOk(await loadDocument('test/fixtures/large.md'));

    expect(doc.blocks.length, greaterThan(4000));
    expect(doc.headings, hasLength(1300));
    expect(doc.headings.last.text, 'Section 1300');
  });

  group('isSupportedDocumentName', () {
    for (final name in [
      'a.md',
      'A.MD',
      'notes.markdown',
      'read.me.txt',
      'page.html',
      'PAGE.HTM',
    ]) {
      test(
        'accepts $name',
        () => expect(isSupportedDocumentName(name), isTrue),
      );
    }
    for (final name in ['a.pdf', 'md', 'a.md.exe', 'a.xhtml', '', '.md']) {
      test(
        'rejects "$name"',
        () => expect(isSupportedDocumentName(name), isFalse),
      );
    }
  });

  group('isPdfDocumentName', () {
    for (final name in ['a.pdf', 'A.PDF', 'scan.v2.pdf']) {
      test('accepts $name', () => expect(isPdfDocumentName(name), isTrue));
    }
    for (final name in ['a.md', 'pdf', 'a.pdf.exe', '', '.pdf']) {
      test('rejects "$name"', () => expect(isPdfDocumentName(name), isFalse));
    }
  });

  group('isHtmlDocumentName', () {
    for (final name in ['a.html', 'A.HTM', 'v1.2.html']) {
      test('accepts $name', () => expect(isHtmlDocumentName(name), isTrue));
    }
    for (final name in ['a.md', 'html', 'a.html.txt', '', '.html']) {
      test('rejects "$name"', () => expect(isHtmlDocumentName(name), isFalse));
    }
  });

  group('isOpenableDocumentName', () {
    for (final name in ['a.md', 'read.me.txt', 'a.pdf', 'a.html']) {
      test('accepts $name', () => expect(isOpenableDocumentName(name), isTrue));
    }
    for (final name in ['a.docx', 'pdf', 'a.pdf.exe', '', '.pdf']) {
      test(
        'rejects "$name"',
        () => expect(isOpenableDocumentName(name), isFalse),
      );
    }
  });
}
