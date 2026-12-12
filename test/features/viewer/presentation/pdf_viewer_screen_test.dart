import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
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

  testWidgets('the counter follows scrolling', (tester) async {
    await pumpPdf(tester, open: () async => Ok(document(20)));
    await tester.pumpAndSettle();
    ScrollPosition scroll() => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(BlockList),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    // Pages are about 1023 px apart (784 px wide plus gaps), and page 5
    // fills 4090-5113: all of a 544 px viewport from 4500.
    scroll().jumpTo(4500);
    await tester.pumpAndSettle();
    expect(find.text('5 / 20'), findsOneWidget);

    scroll().jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('1 / 20'), findsOneWidget);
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

  testWidgets('⌘F in a PDF says that pages cannot be searched', (tester) async {
    await pumpPdf(tester, open: () async => Ok(document(2)));
    await tester.pumpAndSettle();

    expect(sendToFocus(const FindIntent()), isTrue);
    await tester.pump();

    expect(find.text("PDF pages can't be searched."), findsOneWidget);
  });

  group('zoom', () {
    final recorded = <int>[];

    Future<void> pumpZoomable(WidgetTester tester) async {
      recorded.clear();
      await pumpPdf(
        tester,
        open: () async => Ok(document(2)),
        render: (request) async {
          recorded.add(request.width);
          return onePng;
        },
      );
      await tester.pumpAndSettle();
    }

    double pagesWidth(WidgetTester tester) =>
        tester.getSize(find.byKey(const Key('pdf-pages'))).width;

    testWidgets('⌘= in a PDF zooms the pages, not the text', (tester) async {
      await pumpZoomable(tester);
      final before = pagesWidth(tester);
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.byType(PdfViewerScreen)),
      );

      expect(sendToFocus(const ResizeIntent(SizeStep.larger)), isTrue);
      await tester.pumpAndSettle();

      expect(pagesWidth(tester), closeTo(before * 1.25, 0.01));
      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(PdfViewerScreen))),
        scaler,
      );
    });

    testWidgets('zoomed pages request a wider bitmap, capped at 2048', (
      tester,
    ) async {
      // 800 logical px at 1x, so the fit-width request is far below the cap.
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await pumpZoomable(tester);
      final base = recorded.reduce((a, b) => a > b ? a : b);

      recorded.clear();
      sendToFocus(const ResizeIntent(SizeStep.larger));
      await tester.pumpAndSettle();
      expect(recorded, isNotEmpty);
      expect(recorded.first, greaterThan(base));

      recorded.clear();
      for (var i = 0; i < 10; i++) {
        sendToFocus(const ResizeIntent(SizeStep.larger));
      }
      await tester.pumpAndSettle();
      expect(recorded, isNotEmpty);
      expect(recorded.every((w) => w <= 2048), isTrue);
    });

    testWidgets('⌘= in the go to page dialog zooms the pages behind it', (
      tester,
    ) async {
      await pumpZoomable(tester);
      final before = pagesWidth(tester);
      await tester.tap(find.text('1 / 2'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      // Unhandled, the menu would change the Markdown text size instead.
      expect(sendToFocus(const ResizeIntent(SizeStep.larger)), isTrue);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(pagesWidth(tester), closeTo(before * 1.25, 0.01));
    });

    testWidgets('⌘0 returns to fit width', (tester) async {
      await pumpZoomable(tester);
      final before = pagesWidth(tester);

      sendToFocus(const ResizeIntent(SizeStep.larger));
      await tester.pumpAndSettle();
      sendToFocus(const ResizeIntent(SizeStep.actual));
      await tester.pumpAndSettle();

      expect(pagesWidth(tester), before);
    });

    /// The page at the top of the list's viewport, and how far down it the
    /// top edge is, as a fraction of the page's height.
    (int, double) firstVisible(WidgetTester tester) {
      final top = tester.getRect(find.byType(BlockList)).top;
      final pages = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label?.startsWith('Page ') ?? false),
      );
      (int, double)? first;
      var firstTop = double.infinity;
      for (final element in pages.evaluate()) {
        final rect = tester.getRect(find.byWidget(element.widget));
        if (rect.bottom <= top + 0.5 || rect.top >= firstTop) continue;
        final label = (element.widget as Semantics).properties.label!;
        final page = int.parse(label.split(' ')[1]);
        first = (page, (top - rect.top) / rect.height);
        firstTop = rect.top;
      }
      return first!;
    }

    ScrollPosition vertical(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(BlockList),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    Future<void> zoom(WidgetTester tester, SizeStep step) async {
      expect(sendToFocus(ResizeIntent(step)), isTrue);
      await tester.pumpAndSettle();
    }

    testWidgets('zooming keeps the list and the reading position', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(20)));
      await tester.pumpAndSettle();
      vertical(tester).jumpTo(5000);
      await tester.pumpAndSettle();
      final list = tester.state(find.byType(BlockList));
      final (page, fraction) = firstVisible(tester);
      expect(page, greaterThan(4));

      void expectSamePosition(String reason) {
        expect(
          tester.state(find.byType(BlockList)),
          same(list),
          reason: reason,
        );
        final (nowPage, nowFraction) = firstVisible(tester);
        expect(nowPage, page, reason: reason);
        expect(nowFraction, closeTo(fraction, 0.001), reason: reason);
      }

      await zoom(tester, SizeStep.larger);
      expectSamePosition('1.0 -> 1.25');
      await zoom(tester, SizeStep.larger);
      expectSamePosition('1.25 -> 1.5625');
      await zoom(tester, SizeStep.actual);
      expectSamePosition('back to 1.0');
      await zoom(tester, SizeStep.smaller);
      expectSamePosition('1.0 -> 0.8');
      await zoom(tester, SizeStep.actual);
      expectSamePosition('0.8 -> 1.0');
    });

    testWidgets('zooming during a fling stops it where the reader was', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(20)));
      await tester.pumpAndSettle();
      await tester.fling(find.byType(BlockList), const Offset(0, -300), 3000);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.binding.hasScheduledFrame, isTrue, reason: 'mid-fling');
      final (page, fraction) = firstVisible(tester);

      expect(sendToFocus(const ResizeIntent(SizeStep.larger)), isTrue);
      await tester.pumpAndSettle();

      final (nowPage, nowFraction) = firstVisible(tester);
      expect(nowPage, page);
      expect(nowFraction, closeTo(fraction, 0.001));
    });

    testWidgets('zooming during a sideways fling keeps the middle column', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(3)));
      await tester.pumpAndSettle();
      // 1.25^4: room to fling sideways without reaching either end.
      for (var i = 0; i < 4; i++) {
        await zoom(tester, SizeStep.larger);
      }
      final horizontal = tester
          .state<ScrollableState>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable && widget.axis == Axis.horizontal,
            ),
          )
          .position;

      /// The point of the pages in the middle of the viewport, as a
      /// fraction of their width.
      double middle() =>
          (horizontal.pixels + horizontal.viewportDimension / 2) /
          pagesWidth(tester);

      await tester.fling(find.byType(BlockList), const Offset(-50, 0), 1500);
      await tester.pump(const Duration(milliseconds: 20));
      expect(horizontal.isScrollingNotifier.value, isTrue, reason: 'mid-fling');
      final before = middle();

      expect(sendToFocus(const ResizeIntent(SizeStep.larger)), isTrue);
      await tester.pumpAndSettle();

      expect(middle(), closeTo(before, 0.0001));
    });

    testWidgets('a zoomed-in reader scrolled sideways returns to fit width', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(3)));
      await tester.pumpAndSettle();
      final fit = tester.getRect(find.byKey(const Key('pdf-pages')));

      await zoom(tester, SizeStep.larger);
      await zoom(tester, SizeStep.larger);
      await tester.drag(find.byType(BlockList), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await zoom(tester, SizeStep.actual);

      expect(tester.getRect(find.byKey(const Key('pdf-pages'))), fit);
    });

    testWidgets('go to page while zoomed shows that page', (tester) async {
      await pumpPdf(tester, open: () async => Ok(document(20)));
      await tester.pumpAndSettle();
      await zoom(tester, SizeStep.larger);

      await tester.tap(find.text('1 / 20'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('12 / 20'), findsOneWidget);
      final (page, fraction) = firstVisible(tester);
      expect(page, 12);
      expect(fraction, closeTo(0, 0.01));

      // Scrolled up above the page jumped to, into the items laid out
      // upwards from it, the zoom still keeps the position.
      await tester.drag(find.byType(BlockList), const Offset(0, 300));
      await tester.pumpAndSettle();
      final (abovePage, aboveFraction) = firstVisible(tester);
      expect(abovePage, 11);
      await zoom(tester, SizeStep.larger);
      final (nowPage, nowFraction) = firstVisible(tester);
      expect(nowPage, abovePage);
      expect(nowFraction, closeTo(aboveFraction, 0.001));
    });

    testWidgets('⌘- shrinks and centers the pages', (tester) async {
      await pumpZoomable(tester);
      final before = pagesWidth(tester);

      sendToFocus(const ResizeIntent(SizeStep.smaller));
      await tester.pumpAndSettle();

      expect(pagesWidth(tester), closeTo(before / 1.25, 0.01));
      final center = tester.getCenter(find.byKey(const Key('pdf-pages')));
      expect(
        center.dx,
        closeTo(
          tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
          0.01,
        ),
      );
    });
  });
}
