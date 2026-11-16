import 'package:material_ui/material_ui.dart';

/// Paper surfaces, ink text and a restrained terracotta accent.
abstract final class AppTheme {
  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF9B4D35),
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xFFF0AC91) : const Color(0xFF98472F),
          onPrimary: dark ? const Color(0xFF402013) : Colors.white,
          surface: dark ? const Color(0xFF1B1C1A) : const Color(0xFFFAF8F4),
          onSurface: dark ? const Color(0xFFEAE6DF) : const Color(0xFF292C28),
          onSurfaceVariant: dark
              ? const Color(0xFFBCB8AE)
              : const Color(0xFF69685F),
          surfaceContainerLow: dark
              ? const Color(0xFF222420)
              : const Color(0xFFFFFFFF),
          surfaceContainerHighest: dark
              ? const Color(0xFF343630)
              : const Color(0xFFEDEAE3),
          outlineVariant: dark
              ? const Color(0xFF41433B)
              : const Color(0xFFDEDAD1),
        );
    final base = ThemeData(colorScheme: colors);
    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,
      textTheme: base.textTheme.copyWith(
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.65),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.5),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
    );
  }
}
