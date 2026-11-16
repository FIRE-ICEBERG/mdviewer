import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/app.dart';
import 'package:mdviewer/core/preferences.dart';
import 'package:mdviewer/core/theme/app_theme.dart';
import 'package:mdviewer/features/library/data/incoming_files.dart';
import 'package:mdviewer/features/library/data/recents_repository.dart';
import 'package:mdviewer/features/library/presentation/library_providers.dart';
import 'package:mdviewer/l10n/app_localizations.dart';

import 'fakes.dart';
import 'test_preferences.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

/// Overrides every provider that would otherwise touch the platform.
///
/// [incoming] stands in for files handed over by other apps; by default none
/// ever arrive.
Future<List<Override>> testOverrides({
  Map<String, Object> preferences = const {},
  RecentsRepository? recents,
  Stream<IncomingFile>? incoming,
  List<Override> overrides = const [],
}) async => [
  sharedPreferencesProvider.overrideWithValue(
    await testPreferences(preferences),
  ),
  recentsRepositoryProvider.overrideWithValue(
    recents ?? FakeRecentsRepository(),
  ),
  incomingFileProvider.overrideWith(
    (ref) => incoming ?? const Stream<IncomingFile>.empty(),
  ),
  ...overrides,
];

void _setSurface(WidgetTester tester, Size? surfaceSize) {
  if (surfaceSize == null) return;
  tester.view
    ..physicalSize = surfaceSize
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps [home] inside a localized [MaterialApp] and [ProviderScope].
///
/// [preferences] pre-fills the stored settings.
Future<void> pumpApp(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  Map<String, Object> preferences = const {},
  RecentsRepository? recents,
  Stream<IncomingFile>? incoming,
  Size? surfaceSize,
}) async {
  _setSurface(tester, surfaceSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: await testOverrides(
        preferences: preferences,
        recents: recents,
        incoming: incoming,
        overrides: overrides,
      ),
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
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

/// Pumps the real app, starting at the library screen.
Future<void> pumpRealApp(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Map<String, Object> preferences = const {},
  RecentsRepository? recents,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
}) async {
  tester.platformDispatcher
    ..localesTestValue = [locale]
    ..platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: await testOverrides(
        preferences: preferences,
        recents: recents,
        overrides: overrides,
      ),
      child: const MdViewerApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// The provider container of the widget tree under test.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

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
