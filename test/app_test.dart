import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/library/presentation/library_screen.dart';
import 'package:mdviewer/features/settings/data/settings_repository.dart';

import 'helpers/pump_app.dart';

void main() {
  BuildContext homeContext(WidgetTester tester) =>
      tester.element(find.byType(LibraryScreen));

  testWidgets('home screen shows the English empty state', (tester) async {
    await pumpRealApp(tester);

    expect(find.text('MD Viewer'), findsOneWidget);
    expect(find.text('No recent files'), findsOneWidget);
  });

  testWidgets('home screen shows the Korean empty state', (tester) async {
    await pumpRealApp(tester, locale: const Locale('ko'));

    expect(find.text('최근 파일이 없습니다'), findsOneWidget);
  });

  testWidgets('built-in Material strings are localized to Korean', (
    tester,
  ) async {
    await pumpRealApp(tester, locale: const Locale('ko'));

    final localizations = MaterialLocalizations.of(homeContext(tester));
    expect(localizations.backButtonTooltip, '뒤로');
  });

  group('theme', () {
    Brightness brightness(WidgetTester tester) =>
        Theme.of(homeContext(tester)).brightness;

    testWidgets('follows a light platform by default', (tester) async {
      await pumpRealApp(tester);

      expect(brightness(tester), Brightness.light);
    });

    testWidgets('follows a dark platform by default', (tester) async {
      await pumpRealApp(tester, brightness: Brightness.dark);

      expect(brightness(tester), Brightness.dark);
    });

    testWidgets('a stored dark setting wins over a light platform', (
      tester,
    ) async {
      await pumpRealApp(
        tester,
        preferences: {SettingsRepository.themeModeKey: 'dark'},
      );

      expect(brightness(tester), Brightness.dark);
    });

    testWidgets('a stored light setting wins over a dark platform', (
      tester,
    ) async {
      await pumpRealApp(
        tester,
        brightness: Brightness.dark,
        preferences: {SettingsRepository.themeModeKey: 'light'},
      );

      expect(brightness(tester), Brightness.light);
    });
  });
}
