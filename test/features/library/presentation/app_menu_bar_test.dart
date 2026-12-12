import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/menu_intents.dart';
import 'package:mdviewer/core/result.dart';
import 'package:mdviewer/core/window_channel.dart';
import 'package:mdviewer/features/library/presentation/app_menu_bar.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';
import 'package:mdviewer/features/viewer/data/pdf_document.dart';
import 'package:mdviewer/features/viewer/domain/document_parser.dart';
import 'package:mdviewer/features/viewer/presentation/document_failure_view.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_providers.dart';
import 'package:mdviewer/features/viewer/presentation/pdf_viewer_screen.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_providers.dart';
import 'package:mdviewer/features/viewer/presentation/viewer_screen.dart';

import '../../../helpers/pump_app.dart';

// A valid 1x1 PNG, so Image.memory has something it can decode.
final Uint8List _onePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
  'hQGAhKmMIQAAAABJRU5ErkJggg==',
);

final _macOS = TargetPlatformVariant.only(TargetPlatform.macOS);

/// Pumps a menu bar and returns a counter of how often Open… was chosen.
Future<List<int>> _pump(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  Locale? locale,
}) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.menu,
    (_) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.menu,
      null,
    ),
  );
  if (locale != null) {
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }
  final opened = [0];
  await pumpApp(
    tester,
    AppMenuBar(
      onOpen: () => opened[0]++,
      onSettings: () {},
      onSupport: () {},
      onCloseFallback: () {},
      child: const SizedBox(),
    ),
    preferences: preferences,
  );
  return opened;
}

List<PlatformMenuItem> _menus(WidgetTester tester) => tester
    .widget<PlatformMenuBar>(find.byType(PlatformMenuBar, skipOffstage: false))
    .menus;

PlatformMenuItem _item(WidgetTester tester, String menu, String label) {
  final top = _menus(tester).firstWhere((m) => m.label == menu);
  return (top as PlatformMenu).menus
      .expand<PlatformMenuItem>(
        (m) => m is PlatformMenuItemGroup ? m.members : [m],
      )
      .firstWhere((m) => m.label == label);
}

double _scale(WidgetTester tester) =>
    containerOf(tester).read(settingsProvider).fontScale;

void main() {
  testWidgets('Open… calls onOpen and is bound to ⌘O', (tester) async {
    final opened = await _pump(tester);
    final item = _item(tester, 'File', 'Open…');
    expect(
      item.shortcut,
      const SingleActivator(LogicalKeyboardKey.keyO, meta: true),
    );
    item.onSelected!();
    expect(opened[0], 1);
  }, variant: _macOS);

  testWidgets('Larger and Smaller Text step by 0.1 within limits', (
    tester,
  ) async {
    await _pump(tester);
    final larger = _item(tester, 'View', 'Larger Text');
    final smaller = _item(tester, 'View', 'Smaller Text');
    expect(
      larger.shortcut,
      const SingleActivator(LogicalKeyboardKey.equal, meta: true),
    );
    expect(
      smaller.shortcut,
      const SingleActivator(LogicalKeyboardKey.minus, meta: true),
    );
    larger.onSelected!();
    expect(_scale(tester), 1.1);
    for (var i = 0; i < 20; i++) {
      _item(tester, 'View', 'Smaller Text').onSelected!();
    }
    expect(_scale(tester), AppSettings.minFontScale);
    _item(tester, 'View', 'Smaller Text').onSelected!();
    expect(_scale(tester), AppSettings.minFontScale);
  }, variant: _macOS);

  testWidgets('Actual Size resets the text size', (tester) async {
    await _pump(tester, preferences: {'settings.fontScale': 1.5});
    expect(_scale(tester), 1.5);
    final item = _item(tester, 'View', 'Actual Size');
    expect(
      item.shortcut,
      const SingleActivator(LogicalKeyboardKey.digit0, meta: true),
    );
    item.onSelected!();
    expect(_scale(tester), 1.0);
  }, variant: _macOS);

  /// Pumps a menu bar over a focused [Actions] probe that records intents.
  Future<List<Intent>> pumpProbe(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.menu,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.menu,
        null,
      ),
    );
    final received = <Intent>[];
    await pumpApp(
      tester,
      AppMenuBar(
        onOpen: () {},
        onSettings: () {},
        onSupport: () {},
        onCloseFallback: () {},
        child: Actions(
          actions: {
            CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
              onInvoke: received.add,
            ),
            SelectAllTextIntent: CallbackAction<SelectAllTextIntent>(
              onInvoke: received.add,
            ),
            FindIntent: CallbackAction<FindIntent>(onInvoke: received.add),
          },
          child: const Focus(autofocus: true, child: SizedBox()),
        ),
      ),
    );
    await tester.pump();
    return received;
  }

  testWidgets('Edit menu has Copy ⌘C, Select All ⌘A and Find ⌘F', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      _item(tester, 'Edit', 'Copy').shortcut,
      const SingleActivator(LogicalKeyboardKey.keyC, meta: true),
    );
    expect(
      _item(tester, 'Edit', 'Select All').shortcut,
      const SingleActivator(LogicalKeyboardKey.keyA, meta: true),
    );
    expect(
      _item(tester, 'Edit', 'Find…').shortcut,
      const SingleActivator(LogicalKeyboardKey.keyF, meta: true),
    );
    final labels = _menus(tester).map((m) => m.label).toList();
    expect(labels.indexOf('Edit'), labels.indexOf('File') + 1);
    expect(labels.indexOf('View'), labels.indexOf('Edit') + 1);
  }, variant: _macOS);

  testWidgets('Copy sends CopySelectionTextIntent to the focused widget', (
    tester,
  ) async {
    final received = await pumpProbe(tester);
    _item(tester, 'Edit', 'Copy').onSelected!();
    expect(received, [CopySelectionTextIntent.copy]);
  }, variant: _macOS);

  testWidgets('Select All sends SelectAllTextIntent', (tester) async {
    final received = await pumpProbe(tester);
    _item(tester, 'Edit', 'Select All').onSelected!();
    expect(received.single, isA<SelectAllTextIntent>());
  }, variant: _macOS);

  testWidgets('Find sends FindIntent', (tester) async {
    final received = await pumpProbe(tester);
    _item(tester, 'Edit', 'Find…').onSelected!();
    expect(received.single, isA<FindIntent>());
  }, variant: _macOS);

  testWidgets('commands with no focus do nothing', (tester) async {
    await _pump(tester);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(sendToFocus(CopySelectionTextIntent.copy), isFalse);
    expect(sendToFocus(const FindIntent()), isFalse);
    _item(tester, 'Edit', 'Copy').onSelected!();
    _item(tester, 'Edit', 'Select All').onSelected!();
    _item(tester, 'Edit', 'Find…').onSelected!();
    expect(tester.takeException(), isNull);
  }, variant: _macOS);

  testWidgets(
    'Larger Text falls back to the text size when no screen handles it',
    (tester) async {
      await _pump(tester);
      expect(_scale(tester), 1.0);
      _item(tester, 'View', 'Larger Text').onSelected!();
      expect(_scale(tester), 1.1);
    },
    variant: _macOS,
  );

  void mockMenuChannel(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.menu,
      (_) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.menu,
        null,
      ),
    );
  }

  const notesSource = (path: '/docs/notes.md', name: 'notes.md');

  /// A menu bar over a page that can push a [ViewerScreen]; returns how often
  /// the window was asked to close.
  Future<List<int>> pumpCloseable(WidgetTester tester) async {
    mockMenuChannel(tester);
    final closed = [0];
    await pumpApp(
      tester,
      Builder(
        builder: (context) => AppMenuBar(
          onOpen: () {},
          onSettings: () {},
          onSupport: () {},
          onCloseFallback: () => closed[0]++,
          child: Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ViewerScreen(source: notesSource),
                ),
              ),
              child: const Text('push'),
            ),
          ),
        ),
      ),
      overrides: [
        documentProvider(notesSource)
            .overrideWith((ref) async => Ok(parseMarkdown('# Hi\n\ntext'))),
      ],
    );
    await tester.pump();
    return closed;
  }

  testWidgets('File menu has Close ⌘W', (tester) async {
    await _pump(tester);
    expect(
      _item(tester, 'File', 'Close').shortcut,
      const SingleActivator(LogicalKeyboardKey.keyW, meta: true),
    );
  }, variant: _macOS);

  testWidgets('Close ⌘W closes the window from the library', (tester) async {
    final closed = await pumpCloseable(tester);
    _item(tester, 'File', 'Close').onSelected!();
    expect(closed[0], 1);
  }, variant: _macOS);

  testWidgets('Close ⌘W goes back from a viewer', (tester) async {
    final closed = await pumpCloseable(tester);
    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsOneWidget);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsNothing);
    expect(find.text('push'), findsOneWidget);
    expect(closed[0], 0);
  }, variant: _macOS);

  testWidgets('Close ⌘W closes the search first', (tester) async {
    final closed = await pumpCloseable(tester);
    await tester.tap(find.text('push'));
    await tester.pumpAndSettle();
    expect(sendToFocus(const FindIntent()), isTrue);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ViewerScreen), findsOneWidget);
    expect(closed[0], 0);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(ViewerScreen), findsNothing);
    expect(closed[0], 0);
  }, variant: _macOS);

  testWidgets('app menu has Settings… ⌘, and Help has Folio Support', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      _item(tester, 'Folio', 'Settings…').shortcut,
      const SingleActivator(LogicalKeyboardKey.comma, meta: true),
    );
    expect(_item(tester, 'Help', 'Folio Support').shortcut, isNull);
    final labels = _menus(tester).map((m) => m.label).toList();
    expect(labels.last, 'Help');
  }, variant: _macOS);

  testWidgets('Settings… ⌘, opens settings once', (tester) async {
    mockMenuChannel(tester);
    await pumpApp(tester, const LibraryScreen());
    await tester.pump();
    _item(tester, 'Folio', 'Settings…').onSelected!();
    await tester.pumpAndSettle();
    _item(tester, 'Folio', 'Settings…').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
  }, variant: _macOS);

  testWidgets('Folio Support opens https://agle.xyz/ externally', (
    tester,
  ) async {
    mockMenuChannel(tester);
    final opened = <Uri>[];
    await pumpApp(
      tester,
      const LibraryScreen(),
      overrides: [
        linkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    await tester.pump();
    _item(tester, 'Help', 'Folio Support').onSelected!();
    await tester.pump();
    expect(opened, [Uri.parse('https://agle.xyz/')]);
  }, variant: _macOS);

  /// A real library on macOS; returns how often the window was closed.
  Future<List<int>> pumpLibrary(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    mockMenuChannel(tester);
    final closed = [0];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel(windowChannelName),
      (call) async {
        if (call.method == 'close') closed[0]++;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel(windowChannelName),
        null,
      ),
    );
    await pumpApp(tester, const LibraryScreen(), overrides: overrides);
    await tester.pump();
    return closed;
  }

  NavigatorState navigatorOf(WidgetTester tester) =>
      Navigator.of(tester.element(find.byType(LibraryScreen)));

  testWidgets('Close ⌘W on the library closes the window', (tester) async {
    final closed = await pumpLibrary(tester);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(closed[0], 1);
  }, variant: _macOS);

  testWidgets('Close ⌘W goes back from Settings', (tester) async {
    final closed = await pumpLibrary(tester);
    _item(tester, 'Folio', 'Settings…').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(closed[0], 0);
  }, variant: _macOS);

  testWidgets('Close ⌘W goes back from a failure screen', (tester) async {
    final closed = await pumpLibrary(tester);
    navigatorOf(tester).push(
      MaterialPageRoute<void>(
        builder: (_) => const DocumentFailureScreen(
          name: 'x.md',
          failure: FileUnreadable(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DocumentFailureScreen), findsOneWidget);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(DocumentFailureScreen), findsNothing);
    expect(closed[0], 0);
  }, variant: _macOS);

  testWidgets('Close ⌘W closes only the PDF go-to-page dialog', (tester) async {
    const pdf = (path: '/recents/a.pdf', name: 'a.pdf');
    final closed = await pumpLibrary(
      tester,
      overrides: [
        pdfDocumentProvider.overrideWith(
          (ref, source) async => Ok(
            PdfDocument(id: 1, pageSizes: [(width: 612.0, height: 792.0)]),
          ),
        ),
        pdfPageProvider.overrideWith((ref, request) async => _onePng),
      ],
    );
    navigatorOf(tester).push(
      MaterialPageRoute<void>(
        builder: (_) => const PdfViewerScreen(source: pdf),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Go to page'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    _item(tester, 'File', 'Close').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(PdfViewerScreen), findsOneWidget);
    expect(closed[0], 0);
  }, variant: _macOS);

  testWidgets('Settings… ⌘, does not stack over Settings from a viewer', (
    tester,
  ) async {
    await pumpLibrary(tester);
    navigatorOf(tester).push(SettingsScreen.route());
    await tester.pumpAndSettle();
    _item(tester, 'Folio', 'Settings…').onSelected!();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
  }, variant: _macOS);

  testWidgets('Folio Support that fails to open says so', (tester) async {
    await pumpLibrary(
      tester,
      overrides: [linkOpenerProvider.overrideWithValue((uri) async => false)],
    );
    _item(tester, 'Help', 'Folio Support').onSelected!();
    await tester.pump();
    expect(find.text('The link could not be opened.'), findsOneWidget);
  }, variant: _macOS);

  testWidgets('labels are localized', (tester) async {
    await _pump(tester, locale: const Locale('ko'));
    final labels = _menus(tester).map((m) => m.label).toList();
    expect(labels, containsAll(['파일', '보기', '윈도우', '도움말']));
    expect(labels, isNot(contains('File')));
  }, variant: _macOS);

  testWidgets('no menu bar off macOS', (tester) async {
    await _pump(tester);
    expect(find.byType(PlatformMenuBar), findsNothing);
  });
}
