import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores [AppSettings] in shared preferences.
class SettingsRepository {
  new(this._prefs);

  static const String themeModeKey = 'settings.themeMode';
  static const String fontScaleKey = 'settings.fontScale';
  static const String remoteImagesKey = 'settings.allowRemoteImages';

  final SharedPreferencesWithCache _prefs;

  /// Reads the settings from the in-memory cache, so it is synchronous.
  /// Anything missing, mistyped or out of range falls back to a safe value.
  AppSettings load() {
    const defaults = AppSettings();
    return AppSettings(
      themeMode:
          switch (_prefs.get(themeModeKey)) {
            final String name => ThemeMode.values.asNameMap()[name],
            _ => null,
          } ??
          defaults.themeMode,
      fontScale: switch (_prefs.get(fontScaleKey)) {
        final num scale => scale.toDouble().clamp(
          AppSettings.minFontScale,
          AppSettings.maxFontScale,
        ),
        _ => defaults.fontScale,
      },
      allowRemoteImages: switch (_prefs.get(remoteImagesKey)) {
        final bool allow => allow,
        _ => defaults.allowRemoteImages,
      },
    );
  }

  Future<void> save(AppSettings settings) async {
    await _prefs.setString(themeModeKey, settings.themeMode.name);
    await _prefs.setDouble(fontScaleKey, settings.fontScale);
    await _prefs.setBool(remoteImagesKey, settings.allowRemoteImages);
  }
}
