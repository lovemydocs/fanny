import 'package:flutter/material.dart';

import '../design/design.dart';

/// Field-notebook theme for the example: dark-first, amber accent.
abstract final class AppTheme {
  // Dark palette
  static const darkBg = Color(0xFF111412);
  static const darkSurface = Color(0xFF191D1A);
  static const darkElevated = Color(0xFF222723);
  static const darkText = Color(0xFFECEDE8);
  static const darkMuted = Color(0xFFA3A9A1);
  static const darkAccent = Color(0xFFE0A458);
  static const darkSuccess = Color(0xFF6FBF8A);
  static const darkWarning = Color(0xFFE07A5F);
  static const darkOutline = Color(0xFF2C322E);

  // Light palette
  static const lightBg = Color(0xFFF6F5F1);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightElevated = Color(0xFFEEEDE7);
  static const lightText = Color(0xFF1B1F1C);
  static const lightMuted = Color(0xFF5C635C);
  static const lightAccent = Color(0xFFB5701F);
  static const lightSuccess = Color(0xFF2E7D4F);
  static const lightWarning = Color(0xFFB3402A);
  static const lightOutline = Color(0xFFDDDAD2);

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final accent = isDark ? darkAccent : lightAccent;
    final onAccent = isDark ? const Color(0xFF1A1408) : Colors.white;
    final surface = isDark ? darkSurface : lightSurface;
    final elevated = isDark ? darkElevated : lightElevated;
    final bg = isDark ? darkBg : lightBg;
    final text = isDark ? darkText : lightText;
    final muted = isDark ? darkMuted : lightMuted;
    final outline = isDark ? darkOutline : lightOutline;
    final success = isDark ? darkSuccess : lightSuccess;
    final warning = isDark ? darkWarning : lightWarning;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: elevated,
      onSecondary: text,
      tertiary: success,
      onTertiary: isDark ? darkBg : Colors.white,
      error: warning,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: outline,
      surfaceContainerHighest: elevated,
      surfaceContainerHigh: elevated,
      surfaceContainer: isDark ? darkSurface : lightElevated,
      surfaceContainerLow: surface,
      surfaceContainerLowest: bg,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
    );

    final textTheme = _textTheme(base.textTheme, text, muted);

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      dividerTheme: DividerThemeData(
        color: outline,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        isDense: true,
        labelStyle: TextStyle(color: muted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppTokens.borderSmall,
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        AppPalette(
          elevated: elevated,
          success: success,
          warning: warning,
          accent: accent,
        ),
      ],
    );
  }

  static TextTheme _textTheme(TextTheme base, Color text, Color muted) {
    TextStyle style(
      double size,
      FontWeight weight, {
      Color? color,
      double height = 1.3,
      double? letterSpacing,
      List<FontFeature>? features,
      String? fontFamily,
    }) {
      return TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color ?? text,
        height: height,
        letterSpacing: letterSpacing,
        fontFeatures: features,
        fontFamily: fontFamily,
      );
    }

    return base.copyWith(
      headlineLarge: style(28, FontWeight.w600, features: AppTokens.tabular),
      headlineMedium: style(24, FontWeight.w600),
      headlineSmall: style(28, FontWeight.w600, features: AppTokens.tabular),
      titleLarge: style(24, FontWeight.w600),
      titleMedium: style(15, FontWeight.w600),
      titleSmall: style(15, FontWeight.w600),
      bodyLarge: style(15, FontWeight.w400),
      bodyMedium: style(15, FontWeight.w400),
      bodySmall: style(13, FontWeight.w400, color: muted),
      labelLarge: style(15, FontWeight.w600),
      labelMedium: style(12, FontWeight.w600),
      labelSmall: style(
        12,
        FontWeight.w500,
        color: muted,
        fontFamily: 'monospace',
      ),
    );
  }
}

/// App-specific colors beyond [ColorScheme].
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.elevated,
    required this.success,
    required this.warning,
    required this.accent,
  });

  final Color elevated;
  final Color success;
  final Color warning;
  final Color accent;

  static AppPalette of(BuildContext context) {
    final extension = Theme.of(context).extension<AppPalette>();
    if (extension != null) return extension;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppPalette(
      elevated: isDark ? AppTheme.darkElevated : AppTheme.lightElevated,
      success: isDark ? AppTheme.darkSuccess : AppTheme.lightSuccess,
      warning: isDark ? AppTheme.darkWarning : AppTheme.lightWarning,
      accent: isDark ? AppTheme.darkAccent : AppTheme.lightAccent,
    );
  }

  @override
  AppPalette copyWith({
    Color? elevated,
    Color? success,
    Color? warning,
    Color? accent,
  }) {
    return AppPalette(
      elevated: elevated ?? this.elevated,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      accent: accent ?? this.accent,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      elevated: Color.lerp(elevated, other.elevated, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
    );
  }
}
