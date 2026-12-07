// Store screenshots. Not part of `flutter test`; run through
// tool/store_screenshots/capture.sh, which passes LOCALE and SHOT_DIR.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/main.dart' as app;
import 'package:path/path.dart' as p;

import 'screenshot_documents.dart';

const _locale = String.fromEnvironment('LOCALE', defaultValue: 'en');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('store screenshots', (tester) async {
    final docs = screenshotDocuments[_locale]!;
    binding.platformDispatcher
      ..localesTestValue = [const Locale(_locale)]
      ..platformBrightnessTestValue = Brightness.light;
    await app.main();
    // Android captures the Flutter surface only after converting it once.
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
    await _settle(tester);

    // Seed the library. The last import is listed first.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(LibraryScreen)),
    );
    final recents = container.read(recentsProvider.notifier);
    for (final file in await container.read(recentsProvider.future)) {
      await recents.remove(file);
    }
    final temp = await Directory.systemTemp.createTemp('shots');
    for (final doc in docs.files.reversed) {
      final path = p.join(temp.path, doc.name);
      await File(path).writeAsString(doc.content);
      await recents.importFile((path: path, name: doc.name));
    }
    await _settle(tester);

    Future<void> shot(String name) async {
      await _settle(tester);
      await binding.takeScreenshot('${_locale}_$name');
    }

    await shot('1_library');

    await tester.tap(find.text(docs.files.first.name));
    await _settle(tester);
    await shot('2_document');

    await tester.tap(find.byIcon(Icons.toc));
    await shot('3_contents');
    await tester.tap(find.text(docs.tocTarget).last);
    await shot('4_code');

    await tester.tap(find.byIcon(Icons.search));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), docs.searchTerm);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('5_search');

    // System back: the first closes the search, the second the document.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    binding.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.tap(find.text(docs.files.first.name));
    await shot('6_dark');
  });
}

/// File I/O and parsing run on real threads, so settle a few rounds.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pumpAndSettle();
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}
