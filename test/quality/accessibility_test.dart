import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const source = (path: '/docs/notes.md', name: 'notes.md');
  const smallPhone = Size(320, 568);

  // No links: an inline link is a legitimately small tap target.
  const document = '''
# A fairly long heading that has to wrap on a narrow screen

Paragraph with **bold**, *emphasis* and `inline code`.

- [x] Done task
- [ ] Open task
  - Nested item

> Quoted text

| Name | Quantity | Note |
|------|---------:|------|
| Apple | 3 | fresh |

```dart
void main() => print('a line that is much wider than a small screen');
```
''';

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    double textScale = 1,
    Size? surfaceSize,
  }) async {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(
      tester,
      screen,
      surfaceSize: surfaceSize,
      recents: FakeRecentsRepository(
        initial: [
          recentFile(2, name: 'a-very-long-file-name-that-will-not-fit.md'),
          recentFile(1),
        ],
      ),
      overrides: [
        documentProvider(source)
            .overrideWith((ref) async => Ok(parseMarkdown(document))),
      ],
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Search in document'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'task');
    await tester.pump(DocumentSearch.debounce);
    await tester.pump();
  }

  final screens = <String, Widget>{
    'library': const LibraryScreen(),
    'settings': const SettingsScreen(),
    'viewer': const ViewerScreen(source: source),
  };

  group('at twice the system text size on a small phone', () {
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name lays out without overflow', (tester) async {
        await pumpScreen(tester, screen, textScale: 2, surfaceSize: smallPhone);

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('search bar lays out without overflow', (tester) async {
      await pumpScreen(
        tester,
        screens['viewer']!,
        textScale: 2,
        surfaceSize: smallPhone,
      );

      await openSearch(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('table of contents lays out without overflow', (tester) async {
      await pumpScreen(
        tester,
        screens['viewer']!,
        textScale: 2,
        surfaceSize: smallPhone,
      );

      await tester.tap(find.byTooltip('Table of contents'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('document text follows the system text size', (tester) async {
      await pumpScreen(
        tester,
        screens['viewer']!,
        textScale: 2,
        // Tall enough that the paragraph is on screen below the heading.
        surfaceSize: const Size(800, 3000),
      );

      final paragraph = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().startsWith('Paragraph'),
        ),
      );
      expect(paragraph.textScaler.scale(10), 20);
    });
  });

  group('guidelines', () {
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name: tap targets are large enough and labeled', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpScreen(tester, screen);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('$name: text contrast is sufficient', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpScreen(tester, screen);

        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    testWidgets('search bar: tap targets are large enough and labeled', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, screens['viewer']!);
      await openSearch(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  group('icon-only buttons have a tooltip', () {
    void expectAllLabeled(WidgetTester tester) {
      final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
      expect(buttons, isNotEmpty);
      for (final button in buttons) {
        expect(button.tooltip, isNotEmpty, reason: '${button.icon}');
      }
    }

    testWidgets('library', (tester) async {
      await pumpScreen(tester, screens['library']!);
      expectAllLabeled(tester);
    });

    testWidgets('viewer', (tester) async {
      await pumpScreen(tester, screens['viewer']!);
      expectAllLabeled(tester);
    });

    testWidgets('viewer while searching', (tester) async {
      await pumpScreen(tester, screens['viewer']!);
      await openSearch(tester);
      expectAllLabeled(tester);
    });
  });
}
