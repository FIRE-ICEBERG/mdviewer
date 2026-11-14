import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mdviewer/features/settings/data/settings_repository.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';

import '../../helpers/test_preferences.dart';

void main() {
  test('defaults: system theme, normal text, remote images off', () async {
    final settings = SettingsRepository(await testPreferences()).load();

    expect(settings, const AppSettings());
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.fontScale, 1);
    expect(settings.allowRemoteImages, isFalse);
  });

  test('saved settings are loaded again', () async {
    final prefs = await testPreferences();
    const saved = AppSettings(
      themeMode: ThemeMode.dark,
      fontScale: 1.4,
      allowRemoteImages: true,
    );

    await SettingsRepository(prefs).save(saved);

    expect(SettingsRepository(prefs).load(), saved);
  });

  test('unknown or mistyped stored values fall back to defaults', () async {
    final prefs = await testPreferences({
      SettingsRepository.themeModeKey: 'sepia',
      SettingsRepository.fontScaleKey: 'huge',
      SettingsRepository.remoteImagesKey: 'yes',
    });

    expect(SettingsRepository(prefs).load(), const AppSettings());
  });

  test('an out-of-range font scale is clamped', () async {
    final tooBig = await testPreferences({
      SettingsRepository.fontScaleKey: 9.0,
    });
    expect(
      SettingsRepository(tooBig).load().fontScale,
      AppSettings.maxFontScale,
    );

    final tooSmall = await testPreferences({
      SettingsRepository.fontScaleKey: 0.1,
    });
    expect(
      SettingsRepository(tooSmall).load().fontScale,
      AppSettings.minFontScale,
    );
  });

  test('copyWith changes only the given field', () {
    const settings = AppSettings(fontScale: 1.2);

    expect(
      settings.copyWith(themeMode: ThemeMode.light),
      const AppSettings(themeMode: ThemeMode.light, fontScale: 1.2),
    );
  });
}
