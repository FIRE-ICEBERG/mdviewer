// Store screenshots. Not part of `flutter test`; run through
// tool/store_screenshots/capture.sh, which passes LOCALE and SHOT_DIR.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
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
    if (Platform.isMacOS) {
      // The test binding pins the view to 800x600 at 1x; use the real window
      // size (1280x800 points) at Retina density: 2560x1600 pixels.
      tester.view
        ..physicalSize = const Size(2560, 1600)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }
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
      final key = '${_locale}_$name';
      if (Platform.isMacOS) {
        await _captureMacOS(tester, binding, key);
      } else {
        await binding.takeScreenshot(key);
      }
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

/// The macOS integration_test plugin has no `captureScreenshot`, so render the
/// root layer to a PNG and hand it to the driver through `reportData`, which
/// writes it to disk (test_driver/integration_test.dart).
Future<void> _captureMacOS(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  String name,
) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  // The root layer already carries the device-pixel-ratio transform, so its
  // bounds are physical pixels and the image is taken at 1x.
  final ratio = view.flutterView.devicePixelRatio;
  final image = await tester.runAsync(
    () => layer.toImage(Offset.zero & (view.size * ratio)),
  );
  final bytes = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.png),
  );
  image!.dispose();
  final data = binding.reportData ??= <String, dynamic>{};
  final shots =
      (data['macos_screenshots'] ??= <String, dynamic>{})
          as Map<String, dynamic>;
  shots[name] = base64Encode(bytes!.buffer.asUint8List());
}
