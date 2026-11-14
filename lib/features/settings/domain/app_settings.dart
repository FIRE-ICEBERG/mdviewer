import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:meta/meta.dart';

/// Reader preferences.
@immutable
final class AppSettings {
  const new({
    this.themeMode = ThemeMode.system,
    this.fontScale = 1,
    this.allowRemoteImages = false,
  });

  static const double minFontScale = 0.8;
  static const double maxFontScale = 2;

  final ThemeMode themeMode;

  /// Multiplier for document text, applied on top of the system text scale.
  final double fontScale;

  /// Off by default: fetching an image tells its server the document was
  /// opened.
  final bool allowRemoteImages;

  AppSettings copyWith({
    ThemeMode? themeMode,
    double? fontScale,
    bool? allowRemoteImages,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    fontScale: fontScale ?? this.fontScale,
    allowRemoteImages: allowRemoteImages ?? this.allowRemoteImages,
  );

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.themeMode == themeMode &&
      other.fontScale == fontScale &&
      other.allowRemoteImages == allowRemoteImages;

  @override
  int get hashCode => Object.hash(themeMode, fontScale, allowRemoteImages);
}
