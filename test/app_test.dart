import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/app.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Brightness brightness = Brightness.light,
  }) async {
    tester.platformDispatcher
      ..localesTestValue = [locale]
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(const ProviderScope(child: MdViewerApp()));
    await tester.pumpAndSettle();
  }

  BuildContext homeContext(WidgetTester tester) =>
      tester.element(find.byType(LibraryScreen));

  testWidgets('home screen shows the English empty state', (tester) async {
    await pumpApp(tester);

    expect(find.text('MD Viewer'), findsOneWidget);
    expect(find.text('No recent files'), findsOneWidget);
  });

  testWidgets('home screen shows the Korean empty state', (tester) async {
    await pumpApp(tester, locale: const Locale('ko'));

    expect(find.text('최근 파일이 없습니다'), findsOneWidget);
  });

  testWidgets('built-in Material strings are localized to Korean', (
    tester,
  ) async {
    await pumpApp(tester, locale: const Locale('ko'));

    final localizations = MaterialLocalizations.of(homeContext(tester));
    expect(localizations.backButtonTooltip, '뒤로');
  });

  testWidgets('uses the light theme when the platform is light', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(Theme.of(homeContext(tester)).brightness, Brightness.light);
  });

  testWidgets('uses the dark theme when the platform is dark', (tester) async {
    await pumpApp(tester, brightness: Brightness.dark);

    expect(Theme.of(homeContext(tester)).brightness, Brightness.dark);
  });
}
