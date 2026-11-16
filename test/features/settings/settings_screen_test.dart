import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/core/preferences.dart';
import 'package:mdviewer/features/settings/data/settings_repository.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:mdviewer/features/settings/presentation/settings_providers.dart';
import 'package:mdviewer/features/settings/presentation/settings_screen.dart';

import '../../helpers/pump_app.dart';

void main() {
  Future<void> openSettings(
    WidgetTester tester, {
    Map<String, Object> preferences = const {},
  }) async {
    await pumpRealApp(tester, preferences: preferences);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
  }

  AppSettings settings(WidgetTester tester) =>
      containerOf(tester).read(settingsProvider);

  Object? stored(WidgetTester tester, String key) =>
      containerOf(tester).read(sharedPreferencesProvider).get(key);

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness;

  group('theme', () {
    testWidgets('choosing Dark switches the whole app and is stored', (
      tester,
    ) async {
      await openSettings(tester);
      expect(brightness(tester), Brightness.light);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(brightness(tester), Brightness.dark);
      expect(stored(tester, SettingsRepository.themeModeKey), 'dark');
    });

    testWidgets('choosing Light after Dark switches back', (tester) async {
      await openSettings(
        tester,
        preferences: {SettingsRepository.themeModeKey: 'dark'},
      );
      expect(brightness(tester), Brightness.dark);

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();

      expect(brightness(tester), Brightness.light);
    });

    testWidgets('System follows the platform again', (tester) async {
      await openSettings(
        tester,
        preferences: {SettingsRepository.themeModeKey: 'dark'},
      );

      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();

      expect(settings(tester).themeMode, ThemeMode.system);
      expect(brightness(tester), Brightness.light);
    });
  });

  group('text size', () {
    testWidgets('shows the stored size as a percentage', (tester) async {
      await openSettings(
        tester,
        preferences: {SettingsRepository.fontScaleKey: 1.4},
      );

      expect(find.text('140%'), findsOneWidget);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1.4);
    });

    testWidgets('moving the slider changes and stores the size', (
      tester,
    ) async {
      await openSettings(tester);

      tester.widget<Slider>(find.byType(Slider)).onChanged!(1.5);
      await tester.pump();

      expect(settings(tester).fontScale, 1.5);
      expect(find.text('150%'), findsOneWidget);
      expect(stored(tester, SettingsRepository.fontScaleKey), 1.5);
    });

    testWidgets('the slider covers the allowed range in steps of 10%', (
      tester,
    ) async {
      await openSettings(tester);

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, AppSettings.minFontScale);
      expect(slider.max, AppSettings.maxFontScale);
      expect(slider.divisions, 12);
    });
  });

  group('remote images', () {
    testWidgets('are off by default and can be turned on', (tester) async {
      await openSettings(tester);
      expect(settings(tester).allowRemoteImages, isFalse);

      await tester.ensureVisible(find.text('Load remote images'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load remote images'));
      await tester.pump();

      expect(settings(tester).allowRemoteImages, isTrue);
      expect(stored(tester, SettingsRepository.remoteImagesKey), isTrue);
    });
  });

  group('Settings notifier', () {
    testWidgets('clamps a font scale outside the allowed range', (
      tester,
    ) async {
      await openSettings(tester);

      containerOf(tester).read(settingsProvider.notifier).setFontScale(5);

      expect(settings(tester).fontScale, AppSettings.maxFontScale);
    });
  });
}
