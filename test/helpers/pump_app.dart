import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Pumps [home] inside a localized [MaterialApp] and [ProviderScope].
Future<void> pumpApp(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  Size? surfaceSize,
}) async {
  if (surfaceSize != null) {
    tester.view
      ..physicalSize = surfaceSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
}

/// Every text span currently rendered under [scope] (the whole tree if null).
List<TextSpan> renderedSpans(WidgetTester tester, {Finder? scope}) {
  final richTexts = scope == null
      ? find.byType(RichText)
      : find.descendant(of: scope, matching: find.byType(RichText));
  final spans = <TextSpan>[];
  for (final richText in tester.widgetList<RichText>(richTexts)) {
    richText.text.visitChildren((span) {
      if (span is TextSpan) spans.add(span);
      return true;
    });
  }
  return spans;
}
