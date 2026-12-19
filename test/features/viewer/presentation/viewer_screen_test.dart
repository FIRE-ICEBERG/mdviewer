import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/domain/parsed_document.dart';
import 'package:mdviewer/features/viewer/presentation/code_block_view.dart';
import 'package:mdviewer/features/viewer/presentation/document_view.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const source = (path: '/docs/notes.md', name: 'notes.md');

  Future<void> pumpViewer(
    WidgetTester tester,
    Future<Result<ParsedDocument>> Function() load,
  ) async {
    await pumpApp(
      tester,
      const ViewerScreen(source: source),
      overrides: [documentProvider(source).overrideWith((ref) => load())],
    );
    await tester.pump();
  }

  testWidgets('shows the file name and the rendered document', (tester) async {
    await pumpViewer(tester, () async => Ok(parseMarkdown('# Hello\n')));

    expect(find.text('notes.md'), findsOneWidget);
    expect(find.textContaining('Hello', findRichText: true), findsOneWidget);
  });

  testWidgets('shows progress while the document loads', (tester) async {
    final pending = Completer<Result<ParsedDocument>>();
    await pumpViewer(tester, () => pending.future);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('a file of unknown size is only said to be over the limit', (
    tester,
  ) async {
    await pumpViewer(
      tester,
      () async => const Err(FileTooLarge(limitBytes: 10 * 1024 * 1024)),
    );

    expect(
      find.text('This file is larger than the 10 MB limit.'),
      findsOneWidget,
    );
  });

  testWidgets('explains that a file is too large', (tester) async {
    await pumpViewer(
      tester,
      () async => const Err(
        FileTooLarge(
          sizeBytes: 11 * 1024 * 1024 + 512 * 1024,
          limitBytes: 10 * 1024 * 1024,
        ),
      ),
    );

    expect(
      find.text(
        'This file is too large to open (11.5 MB). The limit is 10 MB.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('explains that a file cannot be read', (tester) async {
    await pumpViewer(tester, () async => const Err(FileUnreadable()));

    expect(find.text('This file could not be read.'), findsOneWidget);
  });

  testWidgets('explains that a file type is unsupported', (tester) async {
    await pumpViewer(tester, () async => const Err(UnsupportedFileType()));

    expect(
      find.text(
        'Only .md, .markdown, .txt, .html, .htm and .pdf files can be opened.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an unexpected loading error shows the unreadable message', (
    tester,
  ) async {
    await pumpViewer(tester, () async => throw StateError('boom'));

    expect(find.text('This file could not be read.'), findsOneWidget);
  });

  group('documentProvider', () {
    test('rejects unsupported file names without reading them', () async {
      final container = ProviderContainer.test();

      final result = await container.read(
        documentProvider((path: '/missing/a.pdf', name: 'a.pdf')).future,
      );

      expect(
        (result as Err<ParsedDocument>).failure,
        isA<UnsupportedFileType>(),
      );
    });

    test('loads a supported file', () async {
      final container = ProviderContainer.test();

      // Listened to, as the viewer does: an unwatched load is cancelled.
      final result = await container
          .listen(
            documentProvider((path: 'test/fixtures/basic.md', name: 'basic.md'))
                .future,
            (_, _) {},
          )
          .read();

      expect(result, isA<Ok<ParsedDocument>>());
    });
  });

  group('settings', () {
    double? fontSize(WidgetTester tester, String text) =>
        renderedSpans(tester).firstWhere((s) => s.text == text).style?.fontSize;

    testWidgets('changing the text size re-renders without re-parsing', (
      tester,
    ) async {
      var loads = 0;
      await pumpViewer(tester, () async {
        loads++;
        return Ok(parseMarkdown('Hello\n'));
      });
      final before = fontSize(tester, 'Hello')!;

      containerOf(tester).read(settingsProvider.notifier).setFontScale(1.5);
      await tester.pump();

      expect(fontSize(tester, 'Hello'), before * 1.5);
      expect(loads, 1);
    });

    testWidgets('a stored text size is applied when a document opens', (
      tester,
    ) async {
      await pumpViewer(tester, () async => Ok(parseMarkdown('Hello\n')));
      final normal = fontSize(tester, 'Hello')!;

      containerOf(tester).read(settingsProvider.notifier).setFontScale(2);
      await tester.pump();

      expect(fontSize(tester, 'Hello'), normal * 2);
    });

    double storedScale(WidgetTester tester) =>
        containerOf(tester).read(settingsProvider).fontScale;

    Future<void> pinch(WidgetTester tester, {required double by}) async {
      final center = tester.getCenter(find.byType(DocumentView));
      const half = Offset(40, 0);
      final a = await tester.startGesture(center - half);
      final b = await tester.startGesture(center + half);
      await tester.pump();
      // Several steps, so the gesture clears the scale slop before the
      // final span is reached.
      for (var step = 1; step <= 5; step++) {
        final spread = half * (1 + (by - 1) * step / 5);
        await a.moveTo(center - spread);
        await b.moveTo(center + spread);
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pump();
    }

    testWidgets('pinching out enlarges the text without re-parsing', (
      tester,
    ) async {
      var loads = 0;
      await pumpViewer(tester, () async {
        loads++;
        return Ok(parseMarkdown('Hello\n'));
      });
      final before = fontSize(tester, 'Hello')!;

      await pinch(tester, by: 1.5);

      expect(storedScale(tester), greaterThan(1));
      expect(fontSize(tester, 'Hello'), greaterThan(before));
      expect(loads, 1);
    });

    testWidgets('pinching in stops at the smallest text size', (tester) async {
      await pumpViewer(tester, () async => Ok(parseMarkdown('Hello\n')));

      await pinch(tester, by: 0.2);

      expect(storedScale(tester), AppSettings.minFontScale);
    });

    Future<void> trackpad(
      WidgetTester tester, {
      double scale = 1,
      Offset pan = Offset.zero,
    }) async {
      final center = tester.getCenter(find.byType(DocumentView));
      final g = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await g.panZoomStart(center);
      await g.panZoomUpdate(center, scale: scale, pan: pan);
      await g.panZoomEnd();
      await tester.pump();
    }

    testWidgets('a trackpad pinch enlarges the text without re-parsing', (
      tester,
    ) async {
      var loads = 0;
      await pumpViewer(tester, () async {
        loads++;
        return Ok(parseMarkdown('Hello\n'));
      });

      await trackpad(tester, scale: 1.5);

      expect(storedScale(tester), greaterThan(1));
      expect(loads, 1);
    });

    testWidgets('a trackpad pinch-in stops at the smallest text size', (
      tester,
    ) async {
      await pumpViewer(tester, () async => Ok(parseMarkdown('Hello\n')));

      await trackpad(tester, scale: 0.2);

      expect(storedScale(tester), AppSettings.minFontScale);
    });

    testWidgets('a two-finger trackpad scroll does not resize', (tester) async {
      await pumpViewer(tester, () async => Ok(parseMarkdown('Hello\n')));

      await trackpad(tester, pan: const Offset(0, -200));

      expect(storedScale(tester), 1);
    });

    testWidgets('a one-finger drag scrolls instead of resizing', (
      tester,
    ) async {
      await pumpViewer(tester, () async => Ok(parseMarkdown('Hello\n')));

      await tester.drag(find.byType(DocumentView), const Offset(0, -200));
      await tester.pump();

      expect(storedScale(tester), 1);
    });

    testWidgets('code blocks follow the text size too', (tester) async {
      await pumpViewer(
        tester,
        () async => Ok(parseMarkdown('```\nplain\n```\n')),
      );
      double codeSize() => tester
          .widget<RichText>(
            find
                .descendant(
                  of: find.byType(CodeBlockView),
                  matching: find.byType(RichText),
                )
                .last,
          )
          .text
          .style!
          .fontSize!;
      final before = codeSize();

      containerOf(tester).read(settingsProvider.notifier).setFontScale(1.5);
      await tester.pump();

      expect(codeSize(), closeTo(before * 1.5, 0.001));
    });

    testWidgets('turning remote images on loads them in an open document', (
      tester,
    ) async {
      await pumpViewer(
        tester,
        () async => Ok(parseMarkdown('![logo](https://example.com/a.png)\n')),
      );
      expect(find.byType(Image), findsNothing);

      containerOf(tester)
          .read(settingsProvider.notifier)
          .setAllowRemoteImages(allow: true);
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
    });
  });
}
