import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/settings/data/settings_repository.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/presentation/block_view.dart';
import 'package:mdviewer/features/viewer/presentation/code_block_view.dart';
import 'package:mdviewer/features/viewer/presentation/document_view.dart';
import 'package:mdviewer/features/viewer/presentation/md_image.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';

import '../../../helpers/pump_app.dart';

void main() {
  /// Pumps [markdown] in a [DocumentView] and returns the list that records
  /// every URI handed to the external link opener. With [html], the source
  /// is converted as an HTML page instead.
  Future<List<Uri>> pumpDocument(
    WidgetTester tester,
    String markdown, {
    bool html = false,
    bool allowRemoteImages = false,
    Size surfaceSize = const Size(800, 2400),
  }) async {
    final opened = <Uri>[];
    await pumpApp(
      tester,
      Scaffold(
        body: DocumentView(
          source: (path: '/docs/doc.md', name: 'doc.md'),
          document: html ? parseHtml(markdown) : parseMarkdown(markdown),
        ),
      ),
      surfaceSize: surfaceSize,
      preferences: {SettingsRepository.remoteImagesKey: allowRemoteImages},
      overrides: [
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    return opened;
  }

  void tapLink(WidgetTester tester, String text) {
    final span = renderedSpans(tester)
        .firstWhere((s) => s.text == text && s.recognizer != null);
    (span.recognizer! as TapGestureRecognizer).onTap!();
  }

  group('GFM rendering', () {
    testWidgets('table', (tester) async {
      await pumpDocument(tester, fixture('gfm.md'));

      expect(find.byType(Table), findsOneWidget);
      final table = find.byType(Table);
      for (final cell in ['Name', 'Qty', 'Apple', '12', 'fresh']) {
        expect(
          find.descendant(
            of: table,
            matching: find.textContaining(cell, findRichText: true),
          ),
          findsOneWidget,
          reason: 'cell "$cell"',
        );
      }
    });

    testWidgets('task list shows checked and unchecked boxes', (tester) async {
      await pumpDocument(tester, fixture('gfm.md'));

      expect(find.byIcon(Icons.check_box), findsOneWidget);
      expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
      // A block is one semantics node, so each state must be announced
      // right before the text of its own item.
      final label = tester.getSemantics(find.byIcon(Icons.check_box)).label;
      expect(label, contains('Completed\nDone task'));
      expect(label, contains('Not completed\nOpen task'));
    });

    testWidgets('strikethrough', (tester) async {
      await pumpDocument(tester, fixture('gfm.md'));

      final struck = renderedSpans(tester)
          .where((s) => s.style?.decoration == TextDecoration.lineThrough);
      expect(struck.map((s) => s.text), contains('struck through'));
    });

    testWidgets('autolinks open externally', (tester) async {
      final opened = await pumpDocument(tester, fixture('gfm.md'));

      tapLink(tester, 'https://example.com/auto');

      expect(opened, [Uri.parse('https://example.com/auto')]);
    });
  });

  group('code blocks', () {
    testWidgets('show the language and the code', (tester) async {
      await pumpDocument(tester, fixture('gfm.md'));

      expect(find.byType(CodeBlockView), findsNWidgets(2));
      expect(find.text('python'), findsOneWidget);
      expect(
        find.textContaining('def greet(name):', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('plain fence without language', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('copy button puts the code on the clipboard', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<Object?, Object?>;
            copied = args['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpDocument(tester, '```dart\nvoid main() {}\n```\n');

      await tester.tap(find.byTooltip('Copy code'));
      await tester.pump();

      expect(copied, 'void main() {}');
      expect(find.text('Code copied'), findsOneWidget);
    });

    testWidgets('copy button is at least 48dp', (tester) async {
      await pumpDocument(tester, '```dart\nvoid main() {}\n```\n');

      final size = tester.getSize(
        find.widgetWithIcon(IconButton, Icons.copy_outlined),
      );
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('a known language is tokenized for highlighting', (
      tester,
    ) async {
      await pumpDocument(tester, '```dart\nvoid main() {}\n```\n');

      final spans = renderedSpans(tester, scope: find.byType(CodeBlockView));
      final keyword = spans.firstWhere((s) => s.text == 'void');
      expect(keyword.style?.color, isNotNull);
    });

    testWidgets('an unknown language renders as plain text', (tester) async {
      await pumpDocument(tester, '```nolang\nvoid main() {}\n```\n');

      final spans = renderedSpans(tester, scope: find.byType(CodeBlockView));
      expect(spans.map((s) => s.text), contains('void main() {}'));
    });

    testWidgets('nested in a list still get a code block', (tester) async {
      await pumpDocument(tester, '- item\n\n  ```sh\n  ls -la\n  ```\n');

      expect(find.byType(CodeBlockView), findsOneWidget);
      expect(find.text('sh'), findsOneWidget);
    });
  });

  group('structure', () {
    testWidgets('basic fixture renders nested lists and quotes', (
      tester,
    ) async {
      await pumpDocument(tester, fixture('basic.md'));

      for (final text in ['Deeply nested item', 'Nested quote', 'Step two']) {
        expect(
          find.textContaining(text, findRichText: true),
          findsOneWidget,
          reason: text,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('an HTML page renders its table, list and code natively', (
      tester,
    ) async {
      await pumpDocument(tester, fixture('basic.html'), html: true);

      expect(find.byType(Table), findsOneWidget);
      expect(find.byType(CodeBlockView), findsOneWidget);
      for (final text in ['Basic HTML Page', 'Nested', 'wide']) {
        expect(
          find.textContaining(text, findRichText: true),
          findsWidgets,
          reason: text,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a hostile HTML page renders without scripts or crashes', (
      tester,
    ) async {
      await pumpDocument(tester, fixture('malicious.html'), html: true);

      expect(find.textContaining('alert', findRichText: true), findsNothing);
      expect(find.textContaining('inner', findRichText: true), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('headings are exposed as headers to assistive technology', (
      tester,
    ) async {
      await pumpDocument(tester, '# Title\n\nbody\n');

      expect(
        tester.getSemantics(find.textContaining('Title', findRichText: true)),
        isSemantics(isHeader: true),
      );
    });

    testWidgets('footnotes render without errors', (tester) async {
      await pumpDocument(tester, 'Text[^1].\n\n[^1]: The note.\n');

      expect(
        find.textContaining('The note.', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('thousands of nested quotes render without crashing', (
      tester,
    ) async {
      await pumpDocument(tester, '${'> ' * 3000}deep text\n');

      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('deep text', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('nesting at the limit still lays out', (tester) async {
      await pumpDocument(tester, '${'> ' * 30}text\n');

      expect(tester.takeException(), isNull);
    });

    testWidgets('text is selectable across blocks', (tester) async {
      await pumpDocument(tester, '# Title\n\nbody\n');

      expect(find.byType(SelectionArea), findsOneWidget);
    });

    testWidgets('a large document builds only the blocks near the viewport', (
      tester,
    ) async {
      final markdown = fixture('large.md');
      await pumpDocument(tester, markdown, surfaceSize: const Size(400, 800));

      expect(parseMarkdown(markdown).blocks.length, greaterThan(4000));
      expect(find.byType(BlockView).evaluate().length, lessThan(40));
    });
  });

  group('links', () {
    testWidgets('an https link opens externally', (tester) async {
      final opened = await pumpDocument(tester, fixture('malicious.md'));

      tapLink(tester, 'safe link');

      expect(opened, [Uri.parse('https://example.com/safe')]);
    });

    for (final label in [
      'js link',
      'file link',
      'intent link',
      'custom link',
      'data link',
    ]) {
      testWidgets('$label is blocked with a message', (tester) async {
        final opened = await pumpDocument(tester, fixture('malicious.md'));

        tapLink(tester, label);
        await tester.pump();

        expect(opened, isEmpty);
        expect(
          find.text('This link type is blocked for safety.'),
          findsOneWidget,
        );
      });
    }
  });

  group('raw HTML', () {
    testWidgets('is shown literally instead of being rendered', (tester) async {
      await pumpDocument(tester, fixture('malicious.md'));

      expect(
        find.textContaining(
          "<script>alert('block script')</script>",
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('<b>bold tag</b>', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('hidden comment', findRichText: true),
        findsNothing,
      );
    });
  });

  group('images', () {
    testWidgets('nothing is loaded for unsafe or remote sources by default', (
      tester,
    ) async {
      await pumpDocument(tester, fixture('malicious.md'));

      expect(find.byType(MdImage), findsNWidgets(5));
      expect(find.byType(Image), findsNothing);
      expect(find.text('Image blocked'), findsNWidgets(4));
      expect(find.text('Remote image not loaded'), findsOneWidget);
    });

    testWidgets('unsafe sources stay blocked when remote loading is on', (
      tester,
    ) async {
      await pumpDocument(
        tester,
        fixture('malicious.md'),
        allowRemoteImages: true,
      );

      expect(find.text('Image blocked'), findsNWidgets(4));
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('a remote image loads with a bounded decode width', (
      tester,
    ) async {
      await pumpDocument(
        tester,
        '![logo](https://example.com/logo.png)\n',
        allowRemoteImages: true,
        surfaceSize: const Size(400, 800),
      );

      final provider = tester.widget<Image>(find.byType(Image)).image;
      expect(
        provider,
        isA<ResizeImage>()
            .having((p) => p.width, 'width', 400)
            .having(
              (p) => p.imageProvider,
              'imageProvider',
              isA<NetworkImage>().having(
                (n) => n.url,
                'url',
                'https://example.com/logo.png',
              ),
            ),
      );
    });

    testWidgets('a failed load falls back to a placeholder', (tester) async {
      await pumpDocument(
        tester,
        '![logo](https://example.com/logo.png)\n',
        allowRemoteImages: true,
      );
      // The test HTTP client answers every request with status 400.
      await tester.pumpAndSettle();

      expect(find.text('Image unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an embedded data image in HTML decodes from memory', (
      tester,
    ) async {
      await pumpDocument(
        tester,
        '<p><img alt="dot" src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="></p>',
        html: true,
      );

      final provider = tester.widget<Image>(find.byType(Image)).image;
      expect(
        provider,
        isA<ResizeImage>().having(
          (p) => p.imageProvider,
          'imageProvider',
          isA<MemoryImage>(),
        ),
      );
    });

    testWidgets('a relative image resolves inside the document directory', (
      tester,
    ) async {
      await pumpDocument(tester, '![d](images/diagram.png)\n');

      final provider = tester.widget<Image>(find.byType(Image)).image;
      expect(
        provider,
        isA<ResizeImage>().having(
          (p) => p.imageProvider,
          'imageProvider',
          isA<FileImage>().having(
            (f) => f.file.path,
            'path',
            '/docs/images/diagram.png',
          ),
        ),
      );
    });

    testWidgets('alt text labels the placeholder for screen readers', (
      tester,
    ) async {
      await pumpDocument(tester, '![Company logo](file:///x.png)\n');

      expect(find.bySemanticsLabel(RegExp('Company logo')), findsOneWidget);
    });
  });
}
