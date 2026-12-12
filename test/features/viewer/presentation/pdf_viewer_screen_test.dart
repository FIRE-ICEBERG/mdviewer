import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const source = (path: '/recents/abc.pdf', name: 'scan.pdf');

  // A valid 1x1 PNG, so Image.memory has something it can decode.
  final onePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
    'hQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  PdfDocument document(int pages) => PdfDocument(
    id: 1,
    pageSizes: [for (var i = 0; i < pages; i++) (width: 612.0, height: 792.0)],
  );

  Future<void> pumpPdf(
    WidgetTester tester, {
    required Future<Result<PdfDocument>> Function() open,
    Future<Uint8List> Function(PdfPageRequest request)? render,
  }) async {
    await pumpApp(
      tester,
      const PdfViewerScreen(source: source),
      overrides: [
        pdfDocumentProvider.overrideWith((ref, source) => open()),
        pdfPageProvider.overrideWith(
          (ref, request) => (render ?? (_) async => onePng)(request),
        ),
      ],
    );
  }

  testWidgets('shows progress while the document opens', (tester) async {
    final gate = Completer<Result<PdfDocument>>();
    await pumpPdf(tester, open: () => gate.future);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete(Ok(document(1)));
    await tester.pumpAndSettle();
  });

  testWidgets('shows the pages and the page counter', (tester) async {
    await pumpPdf(tester, open: () async => Ok(document(3)));
    await tester.pumpAndSettle();

    expect(find.text('scan.pdf'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('a protected document shows why', (tester) async {
    await pumpPdf(tester, open: () async => const Err(FileProtected()));
    await tester.pumpAndSettle();

    expect(
      find.text('This file is password-protected and cannot be opened.'),
      findsOneWidget,
    );
  });

  testWidgets('an unexpected error shows the unreadable message', (
    tester,
  ) async {
    await pumpPdf(tester, open: () async => throw StateError('boom'));
    await tester.pumpAndSettle();

    expect(find.text('This file could not be read.'), findsOneWidget);
  });

  testWidgets('a page that fails to render shows an error icon', (
    tester,
  ) async {
    await pumpPdf(
      tester,
      open: () async => Ok(document(1)),
      render: (_) async => throw PlatformException(code: 'render'),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('go to page jumps there and updates the counter', (tester) async {
    await pumpPdf(tester, open: () async => Ok(document(20)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1 / 20'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('12 / 20'), findsOneWidget);
    // The target page is the anchor at the top of the viewport.
    expect(find.bySemanticsLabel('Page 12 of 20'), findsWidgets);
  });

  testWidgets('an out-of-range page is clamped', (tester) async {
    await pumpPdf(tester, open: () async => Ok(document(3)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1 / 3'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '99');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('3 / 3'), findsOneWidget);
  });

  testWidgets('CloseDocumentIntent goes back', (tester) async {
    await pumpApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PdfViewerScreen(source: source),
            ),
          ),
          child: const Text('push'),
        ),
      ),
      overrides: [
        pdfDocumentProvider.overrideWith(
          (ref, source) async => Ok(document(1)),
        ),
        pdfPageProvider.overrideWith((ref, request) async => onePng),
      ],
    );
    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfViewerScreen), findsOneWidget);
    expect(sendToFocus(const CloseDocumentIntent()), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(PdfViewerScreen), findsNothing);
  });
}
