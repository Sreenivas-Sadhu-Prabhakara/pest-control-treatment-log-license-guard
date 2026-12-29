import 'package:flutter/material.dart';

/// The look of the app: a field technician holding a phone on site, often
/// outdoors, entering what was just applied. Large type, large tap targets,
/// strong contrast, and status colours that read at a glance.
class AppTheme {
  AppTheme._();

  /// The one brand colour — a pest-control green.
  static const Color accent = Color(0xFF2F7A4F);

  /// Something is wrong or overdue (expired licence, above-label dose).
  static const Color alertInk = Color(0xFFB42318);

  /// All current / within range.
  static const Color okInk = Color(0xFF15803D);

  /// Due soon, or a figure that could not be checked.
  static const Color warnInk = Color(0xFFB45309);

  static const double tapTarget = 52;

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    );
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontSize: 26,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 15),
        labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 16),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(tapTarget),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
      ),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 12),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerHighest,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(space: 1, thickness: 1),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// A button sized to its content, for use inside a Row (the themed buttons
  /// are full-width by default, which a Row cannot bound).
  static ButtonStyle get compact =>
      OutlinedButton.styleFrom(minimumSize: const Size(0, 44));

  /// A readable version of each status colour on the current surface.
  static Color statusInk(ColorScheme scheme, Color dark, Color light) =>
      scheme.brightness == Brightness.dark ? light : dark;

  static Color alert(ColorScheme s) =>
      statusInk(s, alertInk, const Color(0xFFFF8A80));
  static Color ok(ColorScheme s) =>
      statusInk(s, okInk, const Color(0xFF7BDCA0));
  static Color warn(ColorScheme s) =>
      statusInk(s, warnInk, const Color(0xFFF2C17A));
}
