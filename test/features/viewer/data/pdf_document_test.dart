import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Float64List sizes(List<double> values) => Float64List.fromList(values);

  group('parsePdfOpenResult', () {
    test('decodes the id and one size pair per page', () {
      final result = parsePdfOpenResult({
        'id': 7,
        'pageSizes': sizes([612, 792, 842, 595]),
      });

      final document = (result as Ok<PdfDocument>).value;
      expect(document.id, 7);
      expect(document.pageCount, 2);
      expect(document.pageSizes, const [
        (width: 612.0, height: 792.0),
        (width: 842.0, height: 595.0),
      ]);
    });

    test('a protected document is its own failure', () {
      final result = parsePdfOpenResult({'error': 'protected'});

      expect((result as Err<PdfDocument>).failure, isA<FileProtected>());
    });

    final unreadable = <String, Object?>{
      'null': null,
      'an unknown error': {'error': 'exploded'},
      'no pages': {'id': 1, 'pageSizes': Float64List(0)},
      'an odd number of values': {'id': 1, 'pageSizes': Float64List(3)},
      'a page with no area': {'id': 1, 'pageSizes': Float64List(2)},
      'a non-finite size': {
        'id': 1,
        'pageSizes': Float64List.fromList([double.nan, 792]),
      },
    };
    for (final MapEntry(key: description, value: payload)
        in unreadable.entries) {
      test('$description is unreadable', () {
        final result = parsePdfOpenResult(payload);

        expect((result as Err<PdfDocument>).failure, isA<FileUnreadable>());
      });
    }
  });

  group('channel', () {
    const channel = MethodChannel(pdfChannelName);
    final calls = <MethodCall>[];

    void mock(Object? Function(MethodCall call) handler) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return handler(call);
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    setUp(calls.clear);

    test('open sends the path and decodes the document', () async {
      mock(
        (call) => {
          'id': 3,
          'pageSizes': sizes([612, 792]),
        },
      );

      final result = await openPdf('/recents/a.pdf');

      expect(calls.single.method, 'open');
      expect(calls.single.arguments, {'path': '/recents/a.pdf'});
      expect((result as Ok<PdfDocument>).value.id, 3);
    });

    test('open turns a platform error into unreadable', () async {
      mock((call) => throw PlatformException(code: 'pdf'));

      final result = await openPdf('/recents/a.pdf');

      expect((result as Err<PdfDocument>).failure, isA<FileUnreadable>());
    });

    test('renderPage asks for the page at the given width', () async {
      final png = Uint8List.fromList([1, 2, 3]);
      mock((call) => call.method == 'render' ? png : null);
      final document = PdfDocument(
        id: 3,
        pageSizes: const [(width: 612.0, height: 792.0)],
      );

      final bytes = await document.renderPage(0, width: 1080);

      expect(bytes, png);
      expect(calls.single.arguments, {'id': 3, 'page': 0, 'width': 1080});
    });

    test('renderPage sends a region as page fractions', () async {
      mock((call) => call.method == 'render' ? Uint8List.fromList([1]) : null);
      final document = PdfDocument(
        id: 3,
        pageSizes: const [(width: 612.0, height: 792.0)],
      );

      await document.renderPage(
        0,
        width: 4000,
        region: const Rect.fromLTRB(0.25, 0.5, 0.75, 1),
      );

      expect(calls.single.arguments, {
        'id': 3,
        'page': 0,
        'width': 4000,
        'left': 0.25,
        'top': 0.5,
        'right': 0.75,
        'bottom': 1.0,
      });
    });

    test('close swallows a document that is already gone', () async {
      mock((call) => throw PlatformException(code: 'pdf'));
      final document = PdfDocument(
        id: 3,
        pageSizes: const [(width: 612.0, height: 792.0)],
      );

      await document.close();

      expect(calls.single.method, 'close');
    });
  });
}
