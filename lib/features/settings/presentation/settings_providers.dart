import 'dart:async';

import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:mdviewer/core/preferences.dart';
import 'package:mdviewer/features/settings/data/settings_repository.dart';
import 'package:mdviewer/features/settings/domain/app_settings.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_providers.g.dart';

@Riverpod(keepAlive: true)
SettingsRepository settingsRepository(Ref ref) =>
    SettingsRepository(ref.watch(sharedPreferencesProvider));

/// The reader's settings. Changes apply immediately and are saved in the
/// background.
@Riverpod(keepAlive: true)
class Settings extends _$Settings {
  @override
  AppSettings build() => ref.watch(settingsRepositoryProvider).load();

  void setThemeMode(ThemeMode mode) => _apply(state.copyWith(themeMode: mode));

  /// Sets the text size, kept within the allowed range and to steps of 10%.
  void setFontScale(double scale) {
    final clamped = scale.clamp(
      AppSettings.minFontScale,
      AppSettings.maxFontScale,
    );
    final rounded = (clamped * 10).round() / 10;
    // A pinch calls this every frame; only save actual steps.
    if (rounded == state.fontScale) return;
    _apply(state.copyWith(fontScale: rounded));
  }

  void setAllowRemoteImages({required bool allow}) =>
      _apply(state.copyWith(allowRemoteImages: allow));

  void _apply(AppSettings next) {
    state = next;
    unawaited(ref.read(settingsRepositoryProvider).save(next));
  }
}
