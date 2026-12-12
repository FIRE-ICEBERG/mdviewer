import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/presentation/block_list.dart';
import 'package:mdviewer/features/viewer/presentation/code_block_view.dart';
import 'package:mdviewer/features/viewer/presentation/markdown_style.dart';
import 'package:mdviewer/features/viewer/presentation/toc_drawer.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  const source = (path: '/docs/notes.md', name: 'notes.md');

  Future<List<Uri>> pumpViewer(WidgetTester tester, String markdown) async {
    final opened = <Uri>[];
    await pumpApp(
      tester,
      const ViewerScreen(source: source),
      overrides: [
        documentProvider(source)
            .overrideWith((ref) async => Ok(parseMarkdown(markdown))),
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    await tester.pump();
    return opened;
  }

  ColorScheme colors(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(ViewerScreen))).colorScheme;

  /// Texts of the spans painted as (non-current, current) search matches.
  (List<String>, List<String>) marked(WidgetTester tester) {
    final scheme = colors(tester);
    final match = matchStyle(scheme).backgroundColor;
    final current = currentMatchStyle(scheme).backgroundColor;
    final spans = renderedSpans(tester);
    List<String> withBackground(Color? color) => [
      for (final span in spans)
        if (span.text != null && span.style?.backgroundColor == color)
          span.text!,
    ];
    return (withBackground(match), withBackground(current));
  }

  // Records compare list fields by identity, so check the lists one by one.
  void expectMarked(
    WidgetTester tester, {
    List<String> matches = const [],
    List<String> current = const [],
  }) {
    final (actualMatches, actualCurrent) = marked(tester);
    expect(actualMatches, matches, reason: 'non-current matches');
    expect(actualCurrent, current, reason: 'current match');
  }

  Future<void> search(WidgetTester tester, String query) async {
    if (find.byType(TextField).evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Search in document'));
      await tester.pump();
    }
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(DocumentSearch.debounce);
    await tester.pump();
  }

  group('table of contents', () {
    Future<void> openToc(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Table of contents'));
      await tester.pumpAndSettle();
    }

    Finder entry(String text) =>
        find.descendant(of: find.byType(TocDrawer), matching: find.text(text));

    testWidgets('lists headings indented by level', (tester) async {
      await pumpViewer(tester, '# One\n\ntext\n\n## Two\n\n### Three\n');

      await openToc(tester);

      final one = tester.getTopLeft(entry('One')).dx;
      final two = tester.getTopLeft(entry('Two')).dx;
      final three = tester.getTopLeft(entry('Three')).dx;
      expect(one, lessThan(two));
      expect(two, lessThan(three));
    });

    testWidgets('does not indent when the shallowest level is not 1', (
      tester,
    ) async {
      await pumpViewer(tester, '## Only\n\n### Child\n');

      await openToc(tester);

      final drawerLeft = tester.getTopLeft(find.byType(TocDrawer)).dx;
      expect(tester.getTopLeft(entry('Only')).dx - drawerLeft, 16);
    });

    testWidgets('entries are at least 48dp tall', (tester) async {
      await pumpViewer(tester, '# One\n\n## Two\n');

      await openToc(tester);

      final tile = find.ancestor(
        of: entry('One'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(tile.first).height, greaterThanOrEqualTo(48));
    });

    testWidgets('tapping a heading closes the drawer and jumps to it', (
      tester,
    ) async {
      final markdown = [
        for (var i = 1; i <= 80; i++) '## Section $i\n\nParagraph $i.\n',
      ].join('\n');
      await pumpViewer(tester, markdown);
      expect(
        find.textContaining('Section 60', findRichText: true),
        findsNothing,
      );

      await openToc(tester);
      await tester.scrollUntilVisible(
        entry('Section 60'),
        300,
        scrollable: find.descendant(
          of: find.byType(TocDrawer),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(entry('Section 60'));
      await tester.pumpAndSettle();

      expect(find.byType(TocDrawer), findsNothing);
      final heading = find.textContaining('Section 60', findRichText: true);
      expect(heading, findsOneWidget);
      final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
      expect(tester.getTopLeft(heading).dy, appBarBottom);
    });

    testWidgets('says so when the document has no headings', (tester) async {
      await pumpViewer(tester, 'just text\n');

      await openToc(tester);

      expect(find.text('This document has no headings.'), findsOneWidget);
    });
  });

  group('select all and copy', () {
    final macOS = TargetPlatformVariant.only(TargetPlatform.macOS);
    final longDocument = [for (var i = 0; i < 200; i++) 'para$i'].join('\n\n');

    /// What the last Copy put on the clipboard.
    String? copied;

    setUp(() => copied = null);

    void mockClipboard(WidgetTester tester) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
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
    }

    Future<void> pressMeta(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
    }

    /// Drags the mouse across the first [length] characters of the
    /// paragraph that reads [text].
    Future<void> mouseSelect(
      WidgetTester tester,
      String text,
      int length,
    ) async {
      final paragraph = tester.allRenderObjects
          .whereType<RenderParagraph>()
          .firstWhere((paragraph) => paragraph.text.toPlainText() == text);
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: length),
          )
          .single;
      final middle = (box.top + box.bottom) / 2;
      final gesture = await tester.startGesture(
        paragraph.localToGlobal(Offset(box.left + 0.1, middle)),
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(paragraph.localToGlobal(Offset(box.right, middle)));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    testWidgets('Select All then Copy work right after load', (tester) async {
      mockClipboard(tester);
      await pumpViewer(tester, 'alpha beta\n');
      await tester.pumpAndSettle();

      expect(
        sendToFocus(const SelectAllTextIntent(SelectionChangedCause.keyboard)),
        isTrue,
      );
      await tester.pump();
      expect(sendToFocus(CopySelectionTextIntent.copy), isTrue);
      await tester.pump();

      expect(copied, 'alpha beta');
    }, variant: macOS);

    testWidgets('the menu copies the whole document, not what is built', (
      tester,
    ) async {
      mockClipboard(tester);
      await pumpViewer(tester, longDocument);
      await tester.pumpAndSettle();
      expect(find.text('para199'), findsNothing);

      expect(
        sendToFocus(const SelectAllTextIntent(SelectionChangedCause.keyboard)),
        isTrue,
      );
      await tester.pump();
      // Scrolling builds other blocks but does not change the intent.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(3000);
      await tester.pumpAndSettle();
      expect(sendToFocus(CopySelectionTextIntent.copy), isTrue);
      await tester.pump();

      expect(copied, contains('para0\n'));
      expect(copied, endsWith('para199'));
    }, variant: macOS);

    testWidgets('⌘A then ⌘C copies the whole document', (tester) async {
      mockClipboard(tester);
      await pumpViewer(tester, longDocument);
      await tester.pumpAndSettle();

      await pressMeta(tester, LogicalKeyboardKey.keyA);
      await pressMeta(tester, LogicalKeyboardKey.keyC);

      expect(copied, contains('para0\n'));
      expect(copied, endsWith('para199'));
    }, variant: macOS);

    testWidgets('a mouse selection after select all copies just itself', (
      tester,
    ) async {
      mockClipboard(tester);
      await pumpViewer(tester, longDocument);
      await tester.pumpAndSettle();
      await pressMeta(tester, LogicalKeyboardKey.keyA);

      await mouseSelect(tester, 'para1', 5);
      await pressMeta(tester, LogicalKeyboardKey.keyC);
      expect(copied, 'para1');

      copied = null;
      expect(sendToFocus(CopySelectionTextIntent.copy), isTrue);
      await tester.pump();
      expect(copied, 'para1');
    }, variant: macOS);

    testWidgets('Android keeps the selection area to itself', (tester) async {
      mockClipboard(tester);
      await pumpViewer(tester, longDocument);
      await tester.pumpAndSettle();

      expect(
        sendToFocus(const SelectAllTextIntent(SelectionChangedCause.keyboard)),
        isFalse,
      );
      expect(sendToFocus(CopySelectionTextIntent.copy), isFalse);
      expect(copied, isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('search', () {
    bool fieldFocused(WidgetTester tester) => tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode
        .hasFocus;

    testWidgets('Find opens the search field with focus', (tester) async {
      await pumpViewer(tester, 'cat\n');
      expect(find.byType(TextField), findsNothing);

      expect(sendToFocus(const FindIntent()), isTrue);
      await tester.pump();
      await tester.pump();

      expect(find.byType(TextField), findsOneWidget);
      expect(fieldFocused(tester), isTrue);
    });

    testWidgets('the search icon gives the field focus', (tester) async {
      await pumpViewer(tester, 'cat\n');
      await tester.tap(find.byTooltip('Search in document'));
      await tester.pump();
      await tester.pump();
      expect(fieldFocused(tester), isTrue);
    });

    testWidgets('highlights matches only after the debounce', (tester) async {
      await pumpViewer(tester, 'cat and cat\n\ndog\n\ncat\n');
      await tester.tap(find.byTooltip('Search in document'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'cat');
      await tester.pump(const Duration(milliseconds: 249));
      expectMarked(tester);

      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expectMarked(tester, matches: ['cat', 'cat'], current: ['cat']);
      expect(find.text('1/3'), findsOneWidget);
    });

    testWidgets('typing quickly searches once, for the final text', (
      tester,
    ) async {
      await pumpViewer(tester, 'c ca cat\n');
      await tester.tap(find.byTooltip('Search in document'));
      await tester.pump();

      for (final partial in ['c', 'ca', 'cat']) {
        await tester.enterText(find.byType(TextField), partial);
        await tester.pump(const Duration(milliseconds: 100));
        expectMarked(tester);
      }
      await tester.pump(DocumentSearch.debounce);
      await tester.pump();

      expectMarked(tester, current: ['cat']);
      expect(find.text('1/1'), findsOneWidget);
    });

    testWidgets('next and previous step through matches and wrap', (
      tester,
    ) async {
      await pumpViewer(tester, 'cat and cat\n\ndog\n\ncat\n');
      await search(tester, 'cat');

      await tester.tap(find.byTooltip('Next match'));
      await tester.pump();
      expect(find.text('2/3'), findsOneWidget);
      expect(marked(tester).$2, hasLength(1));

      await tester.tap(find.byTooltip('Next match'));
      await tester.pump();
      await tester.tap(find.byTooltip('Next match'));
      await tester.pump();
      expect(find.text('1/3'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous match'));
      await tester.pump();
      expect(find.text('3/3'), findsOneWidget);
    });

    testWidgets('reports when nothing matches', (tester) async {
      await pumpViewer(tester, 'cat\n');

      await search(tester, 'zebra');

      expect(find.text('0/0'), findsOneWidget);
      expectMarked(tester);
    });

    testWidgets('highlights every part of a match across formatting', (
      tester,
    ) async {
      await pumpViewer(tester, 'foo **bar** baz and more\n');

      await search(tester, 'foo bar');

      expect(marked(tester).$2, ['foo ', 'bar']);
    });

    testWidgets('highlights matches inside code blocks', (tester) async {
      await pumpViewer(tester, '```dart\nvoid main() {}\n```\n');

      await search(tester, 'main');

      final current = currentMatchStyle(colors(tester)).backgroundColor;
      final spans = renderedSpans(tester, scope: find.byType(CodeBlockView));
      expect(
        [
          for (final span in spans)
            if (span.style?.backgroundColor == current) span.text,
        ],
        ['main'],
      );
    });

    testWidgets('a highlighted link still opens', (tester) async {
      final opened = await pumpViewer(
        tester,
        '[safe link](https://example.com)\n',
      );
      await search(tester, 'safe');

      final span = renderedSpans(tester).firstWhere((s) => s.text == 'safe');
      (span.recognizer! as TapGestureRecognizer).onTap!();

      expect(opened, [Uri.parse('https://example.com')]);
    });

    testWidgets('jumps to a match far down the document', (tester) async {
      final markdown = [
        for (var i = 1; i <= 300; i++)
          if (i == 250) 'The needle is here.\n' else 'Paragraph $i.\n',
      ].join('\n');
      await pumpViewer(tester, markdown);
      expect(find.textContaining('needle', findRichText: true), findsNothing);

      await search(tester, 'needle');

      expect(marked(tester).$2, ['needle']);
    });

    testWidgets('next brings a single match back after scrolling away', (
      tester,
    ) async {
      final markdown = [
        for (var i = 1; i <= 300; i++)
          if (i == 250) 'The needle is here.\n' else 'Paragraph $i.\n',
      ].join('\n');
      await pumpViewer(tester, markdown);
      await search(tester, 'needle');
      for (var i = 0; i < 8; i++) {
        await tester.drag(find.byType(BlockList), const Offset(0, 500));
        await tester.pump();
      }
      expectMarked(tester);

      await tester.tap(find.byTooltip('Next match'));
      await tester.pump();

      expectMarked(tester, current: ['needle']);
    });

    testWidgets('closing removes highlights and restores the title', (
      tester,
    ) async {
      await pumpViewer(tester, 'cat and cat\n');
      await search(tester, 'cat');
      expect(find.text('notes.md'), findsNothing);

      await tester.tap(find.byTooltip('Close search'));
      await tester.pump();

      expectMarked(tester);
      expect(find.text('notes.md'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('system back closes the search before leaving', (tester) async {
      await pumpViewer(tester, 'cat\n');
      await search(tester, 'cat');

      await tester.binding.handlePopRoute();
      await tester.pump();

      expect(find.byType(ViewerScreen), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expectMarked(tester);
    });

    testWidgets('search controls meet the 48dp touch target', (tester) async {
      await pumpViewer(tester, 'cat\n');
      await search(tester, 'cat');

      for (final icon in [Icons.keyboard_arrow_up, Icons.keyboard_arrow_down]) {
        final size = tester.getSize(find.widgetWithIcon(IconButton, icon));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
    });
  });

  group('DocumentSearch notifier', () {
    testWidgets('clear cancels a pending search', (tester) async {
      final container =
          ProviderContainer.test(
              overrides: [
                documentProvider(source)
                    .overrideWith((ref) async => Ok(parseMarkdown('cat\n'))),
              ],
            )
            ..listen(documentProvider(source), (_, _) {})
            ..listen(documentSearchProvider(source), (_, _) {});
      await container.read(documentProvider(source).future);
      final notifier = container.read(documentSearchProvider(source).notifier)
        ..setQuery('cat')
        ..clear();

      await tester.pump(DocumentSearch.debounce * 2);

      expect(container.read(documentSearchProvider(source)).matches, isEmpty);
      notifier.next();
      expect(container.read(documentSearchProvider(source)).current, isNull);
    });
  });
}
