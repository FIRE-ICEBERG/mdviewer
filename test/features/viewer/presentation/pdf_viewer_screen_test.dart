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
import 'package:mdviewer/features/viewer/presentation/pdf_rest_signal.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const source = (path: '/recents/abc.pdf', name: 'scan.pdf');

  // A valid 1x1 PNG, so Image.memory has something it can decode.
  final onePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
    'hQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  final detailRequests = <PdfDetailRequest>[];
  setUp(detailRequests.clear);

  Future<Uint8List> record(PdfDetailRequest request) async {
    detailRequests.add(request);
    return onePng;
  }

  PdfDocument document(int pages) => PdfDocument(
    id: 1,
    pageSizes: [for (var i = 0; i < pages; i++) (width: 612.0, height: 792.0)],
  );

  Future<void> pumpPdf(
    WidgetTester tester, {
    required Future<Result<PdfDocument>> Function() open,
    Future<Uint8List> Function(PdfPageRequest request)? render,
    Future<Uint8List> Function(PdfDetailRequest request)? detail,
  }) async {
    await pumpApp(
      tester,
      const PdfViewerScreen(source: source),
      overrides: [
        pdfDocumentProvider.overrideWith((ref, source) => open()),
        pdfPageProvider.overrideWith(
          (ref, request) => (render ?? (_) async => onePng)(request),
        ),
        pdfPageDetailProvider.overrideWith(
          (ref, request) => (detail ?? (_) async => onePng)(request),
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

  group('sharp layer', () {
    final macOS = TargetPlatformVariant.only(TargetPlatform.macOS);

    Future<void> rest(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.pump(PdfRestSignal.quiet);
      await tester.pump();
    }

    testWidgets('asks for the visible part of the page once movement stops', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
      await rest(tester);
      final request = detailRequests.single; // only page 1 fills the view
      expect(request.page, 0);
      expect(request.width, 2400);
      expect(request.region.left, 0);
      expect(request.region.right, 1);
      expect(request.region.top, 0);
    }, variant: macOS);

    testWidgets('nothing is asked while scrolling', (tester) async {
      await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
      await rest(tester);
      detailRequests.clear();
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(BlockList)),
      );
      // Like tester.drag: a first move of slop size settles the gesture arena
      // in favour of the list.
      await gesture.moveBy(const Offset(0, -kDragSlopDefault));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(0, -40));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(detailRequests, isEmpty);
      await gesture.up();
      await rest(tester);
      expect(detailRequests, isNotEmpty);
    }, variant: macOS);

    testWidgets('coming to rest requests a frame by itself', (tester) async {
      await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
      await rest(tester);
      // A zoom is a movement without an animation. Let its frames finish in
      // steps shorter than the quiet period.
      sendToFocus(const ResizeIntent(SizeStep.larger));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
      detailRequests.clear();
      // Run the clock past the quiet period without drawing a frame, as a
      // real timer does: nothing else is animating, so only the screen
      // asking for one can schedule it.
      await tester.binding.delayed(PdfRestSignal.quiet);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump();
      await tester.pump();
      expect(detailRequests, isNotEmpty);
    }, variant: macOS);

    testWidgets('the margin is a tenth of the viewport, not of the slice', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
      await rest(tester);
      await tester.drag(find.byType(BlockList), const Offset(0, -950));
      await rest(tester);
      final viewport = tester.getRect(find.byType(BlockList));
      final page = tester.getRect(find.byType(AspectRatio).first);
      final slice = page.intersect(viewport);
      // Page 1 is about 1035 px tall and a scroll of about 950 leaves only
      // its last ~100 px in view: a slice well under the 54 px margin of the
      // viewport (10% of 544).
      expect(slice.height, lessThan(150));
      expect(slice.height, greaterThan(0));
      // The region reaches 10% of the viewport height (544 / 10 = 54.4 px)
      // above the viewport, snapped down to 1/32. A margin of 10% of the
      // slice would reach only ~10 px above it.
      final reach =
          (viewport.top - viewport.height * 0.1 - page.top) / page.height;
      final expectedTop = (reach * 32).floorToDouble() / 32;
      final first = detailRequests.where((r) => r.page == 0).last;
      expect(first.region.top, expectedTop);
      expect(first.region.bottom, 1);
    }, variant: macOS);

    Rect layerFraction(WidgetTester tester) {
      final page = tester.getRect(find.byType(AspectRatio).first);
      final layer = tester.getRect(find.byKey(const Key('pdf-detail')));
      return Rect.fromLTRB(
        (layer.left - page.left) / page.width,
        (layer.top - page.top) / page.height,
        (layer.right - page.left) / page.width,
        (layer.bottom - page.top) / page.height,
      );
    }

    // Lets images decode: that needs the real event loop, not the fake clock.
    Future<void> decode(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
    }

    final served = <Uint8List>[];
    Future<Uint8List> recordFresh(PdfDetailRequest request) async {
      detailRequests.add(request);
      final bytes = Uint8List.fromList(onePng);
      served.add(bytes);
      return bytes;
    }

    setUp(served.clear);

    Future<void> dragList(WidgetTester tester, double dy) async {
      await tester.drag(find.byType(BlockList), Offset(0, -dy));
      await rest(tester);
    }

    testWidgets('an old layer keeps its own region until the new one decodes', (
      tester,
    ) async {
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: recordFresh,
      );
      await rest(tester);
      await tester.pumpAndSettle();
      final oldRegion = detailRequests.single.region;
      expect(layerFraction(tester).bottom, closeTo(oldRegion.bottom, 0.001));

      detailRequests.clear();
      await dragList(tester, 300);
      await tester.pumpAndSettle();
      final newRegion = detailRequests.where((r) => r.page == 0).last.region;
      expect(newRegion.bottom, greaterThan(oldRegion.bottom));
      // The new bitmap has not decoded: the old one stays in its old place
      // instead of being stretched over the new region.
      expect(layerFraction(tester).bottom, closeTo(oldRegion.bottom, 0.001));

      await decode(tester);
      expect(layerFraction(tester).bottom, closeTo(newRegion.bottom, 0.001));
    }, variant: macOS);

    testWidgets('a replaced layer leaves the image cache', (tester) async {
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: recordFresh,
      );
      await rest(tester);
      await tester.pumpAndSettle();
      final first = served.first;
      final key = await MemoryImage(first).obtainKey(ImageConfiguration.empty);
      expect(tester.binding.imageCache.statusForKey(key).tracked, isTrue);

      await dragList(tester, 300);
      await tester.pumpAndSettle();
      await decode(tester);

      expect(tester.binding.imageCache.statusForKey(key).tracked, isFalse);
    }, variant: macOS);

    testWidgets('a nudge inside the shown layer asks for nothing', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
      await rest(tester);
      final before = tester.getRect(find.byType(AspectRatio).first).top;
      detailRequests.clear();
      // The shown region reaches 0.59375 * 1035 = 614 px down the page; the
      // view's bottom edge starts at 532 px and may move by up to 82 px
      // before the visible part passes it. The margin would ask again
      // after a scroll of about 25 px.
      await dragList(tester, 90);
      final moved = before - tester.getRect(find.byType(AspectRatio).first).top;
      expect(moved, inInclusiveRange(40, 80));
      expect(detailRequests, isEmpty);
    }, variant: macOS);

    testWidgets('one render in flight; the latest wanted region follows', (
      tester,
    ) async {
      final gate = Completer<Uint8List>();
      var first = true;
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: (request) {
          detailRequests.add(request);
          if (first) {
            first = false;
            return gate.future;
          }
          return Future.value(onePng);
        },
      );
      await rest(tester);
      expect(detailRequests, hasLength(1));

      await dragList(tester, 600);
      await dragList(tester, 300);
      // The first render is still held: nothing else reached the renderer.
      expect(detailRequests, hasLength(1));

      gate.complete(onePng);
      await rest(tester);
      await tester.pumpAndSettle();
      final started = detailRequests.skip(1).toList();
      expect(started, isNotEmpty);
      // None of them is the held page-0 region again, and the page that now
      // fills the view got its layer.
      expect(started.map((r) => r.page), contains(1));
      expect(
        detailRequests.map((r) => (r.page, r.region)).toSet(),
        hasLength(detailRequests.length),
      );
    }, variant: macOS);

    testWidgets('zooming back drops the render held for the other width', (
      tester,
    ) async {
      final gate = Completer<Uint8List>();
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: (request) {
          detailRequests.add(request);
          return request.width == 2400 ? Future.value(onePng) : gate.future;
        },
      );
      await rest(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pdf-detail')), findsOneWidget);

      sendToFocus(const ResizeIntent(SizeStep.larger));
      await rest(tester);
      expect(detailRequests.last.width, 3000); // held in flight
      sendToFocus(const ResizeIntent(SizeStep.smaller));
      await rest(tester);
      final before = detailRequests.length;

      gate.complete(onePng);
      await rest(tester);
      await tester.pumpAndSettle();
      await decode(tester);

      // The layer of the original width is still there, and nothing asked
      // for it again.
      expect(find.byKey(const Key('pdf-detail')), findsOneWidget);
      expect(detailRequests, hasLength(before));
    }, variant: macOS);

    testWidgets('a held render for a region left behind does not replace '
        'the layer in view', (tester) async {
      final gate = Completer<Uint8List>();
      Rect? original;
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: (request) {
          detailRequests.add(request);
          original ??= request.region;
          if (request.page == 0 && request.region != original) {
            return gate.future;
          }
          return Future.value(onePng);
        },
      );
      await rest(tester);
      await tester.pumpAndSettle();
      expect(layerFraction(tester).bottom, closeTo(original!.bottom, 0.001));

      await dragList(tester, 500);
      expect(detailRequests.last.region, isNot(original)); // held
      await dragList(tester, -500);
      gate.complete(onePng);
      await rest(tester);
      await tester.pumpAndSettle();
      await decode(tester);

      expect(layerFraction(tester).bottom, closeTo(original!.bottom, 0.001));
    }, variant: macOS);

    testWidgets('a pending decode cannot swap back over a newer width', (
      tester,
    ) async {
      await pumpPdf(
        tester,
        open: () async => Ok(document(20)),
        detail: recordFresh,
      );
      await rest(tester);
      await tester.pumpAndSettle();

      // A same-width layer arrives; its decode needs the real event loop.
      await dragList(tester, 300);
      await tester.pumpAndSettle();
      // A layer of another width is shown at once while that decode waits.
      // (A zoom would rebuild the page's state; a new pixel ratio keeps it.)
      tester.view
        ..devicePixelRatio = 4
        ..physicalSize = const Size(3200, 2400);
      addTearDown(tester.view.reset);
      await rest(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pdf-detail')), findsOneWidget);

      await decode(tester);
      expect(find.byKey(const Key('pdf-detail')), findsOneWidget);
    }, variant: macOS);

    testWidgets('a pixel ratio change at rest asks again at the new width', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
      await rest(tester);
      expect(detailRequests.map((r) => r.width).toSet(), {2400});
      detailRequests.clear();

      // Same 800x600 logical size on a 4x display: 3200 px wanted.
      tester.view
        ..devicePixelRatio = 4
        ..physicalSize = const Size(3200, 2400);
      addTearDown(tester.view.reset);
      await rest(tester);

      expect(detailRequests.map((r) => r.width).toSet(), {3200});
    }, variant: macOS);

    testWidgets('no layer when the page bitmap is already sharp', (
      tester,
    ) async {
      // pumpApp leaves the 2400x1800 physical view at 3x (800x600 logical).
      // Only the ratio is changed, the view would be 2400 logical px wide and
      // want 2400 px. So size the view to 800x600 at 1x: 800 px wanted, 800 px
      // rendered.
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
      await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
      await rest(tester);
      expect(detailRequests, isEmpty);
    }, variant: macOS);

    testWidgets('no layer on Android', (tester) async {
      await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
      await rest(tester);
      expect(detailRequests, isEmpty);
    }); // default test platform is Android

    testWidgets('the layer sits over the region it shows', (tester) async {
      await pumpPdf(tester, open: () async => Ok(document(20)), detail: record);
      await rest(tester);
      await tester.pumpAndSettle();
      final region = detailRequests.single.region;
      final page = tester.getRect(find.byType(AspectRatio).first);
      final layer = tester.getRect(find.byKey(const Key('pdf-detail')));
      expect(layer.left, closeTo(page.left + region.left * page.width, 0.5));
      expect(layer.top, closeTo(page.top + region.top * page.height, 0.5));
      expect(layer.width, closeTo(region.width * page.width, 0.5));
      expect(layer.height, closeTo(region.height * page.height, 0.5));
    }, variant: macOS);

    testWidgets(
      'zooming drops the old layer at once and asks only for the final width',
      (tester) async {
        await pumpPdf(
          tester,
          open: () async => Ok(document(20)),
          detail: record,
        );
        await rest(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pdf-detail')), findsOneWidget);
        detailRequests.clear();

        sendToFocus(const ResizeIntent(SizeStep.larger));
        await tester.pump();
        expect(find.byKey(const Key('pdf-detail')), findsNothing);
        sendToFocus(const ResizeIntent(SizeStep.larger));
        await rest(tester);

        expect(detailRequests.map((r) => r.width).toSet(), {
          (2400 * 1.5625).round(),
        });
      },
      variant: macOS,
    );

    testWidgets('closing the viewer during the quiet period asks for nothing', (
      tester,
    ) async {
      await pumpPdf(tester, open: () async => Ok(document(3)), detail: record);
      // Not pumpAndSettle: it runs the clock past the quiet period.
      await tester.pump();
      await tester.pump();
      expect(find.byType(PdfViewerScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(PdfRestSignal.quiet);
      expect(detailRequests, isEmpty);
      expect(tester.takeException(), isNull);
    }, variant: macOS);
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
