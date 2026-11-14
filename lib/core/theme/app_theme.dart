import 'package:material_ui/material_ui.dart';

/// Light and dark Material 3 themes derived from a single seed color.
abstract final class AppTheme {
  static const _seed = Color(0xFF3B6EA5);

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
  );
}
