import 'package:flutter/material.dart';

import '../design/design.dart';

/// Brand theme for the example app, light and dark.
abstract final class AppTheme {
  static const brand = Color(0xFF0E5A8A);
  static const brandDark = Color(0xFF7FB7DC);
  static const positive = Color(0xFF15803D);
  static const danger = Color(0xFFB91C1C);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: brand,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? brandDark : brand,
          onPrimary: isDark ? const Color(0xFF07232F) : Colors.white,
          surface: isDark ? const Color(0xFF15181C) : Colors.white,
          onSurface: isDark ? const Color(0xFFE8EAED) : const Color(0xFF1A1A1A),
          onSurfaceVariant: isDark
              ? const Color(0xFF9BA3AD)
              : const Color(0xFF6B7280),
          outlineVariant: isDark
              ? const Color(0xFF2C3238)
              : const Color(0xFFE3E6EA),
          error: isDark ? const Color(0xFFF87171) : danger,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark
          ? const Color(0xFF101316)
          : const Color(0xFFF7F8FA),
    );

    return base.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: base.textTheme.titleMedium?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        isDense: true,
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
    );
  }
}
