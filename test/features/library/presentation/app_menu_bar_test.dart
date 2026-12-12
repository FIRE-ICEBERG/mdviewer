import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/library/presentation/app_menu_bar.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';

import '../../../helpers/pump_app.dart';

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
    AppMenuBar(onOpen: () => opened[0]++, child: const SizedBox()),
    preferences: preferences,
  );
  return opened;
}

List<PlatformMenuItem> _menus(WidgetTester tester) =>
    tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar)).menus;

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

  testWidgets('labels are localized', (tester) async {
    await _pump(tester, locale: const Locale('ko'));
    final labels = _menus(tester).map((m) => m.label).toList();
    expect(labels, containsAll(['파일', '보기', '윈도우']));
    expect(labels, isNot(contains('File')));
  }, variant: _macOS);

  testWidgets('no menu bar off macOS', (tester) async {
    await _pump(tester);
    expect(find.byType(PlatformMenuBar), findsNothing);
  });
}
