import 'package:flutter/material.dart';

/// Resolved Fanny colors for one brightness.
///
/// Fanny keeps two fixed looks — light and dark — chosen from the host
/// platform brightness, not from fifteen host-overridable tokens. Call
/// [FannyPalette.of] from widgets so chrome stays isolated from broken
/// host [ThemeData] while still tracking system light/dark.
@immutable
final class FannyColors {
  const FannyColors({
    required this.brightness,
    required this.ink,
    required this.paper,
    required this.blue,
    required this.warm,
    required this.warmSoft,
    required this.green,
    required this.successSoft,
    required this.dangerSoft,
    required this.warningSoft,
    required this.highlight,
    required this.lemon,
    required this.line,
    required this.muted,
    required this.mutedStrong,
    required this.warning,
    required this.info,
    required this.infoSoft,
    required this.surface,
    required this.inset,
    required this.overlaySurface,
    required this.overlayForeground,
  });

  final Brightness brightness;
  final Color ink;
  final Color paper;
  final Color blue;
  final Color warm;
  final Color warmSoft;
  final Color green;
  final Color successSoft;
  final Color dangerSoft;
  final Color warningSoft;
  final Color highlight;
  final Color lemon;
  final Color line;
  final Color muted;
  final Color mutedStrong;
  final Color warning;
  final Color info;
  final Color infoSoft;
  final Color surface;
  final Color inset;
  final Color overlaySurface;
  final Color overlayForeground;

  static const light = FannyColors(
    brightness: Brightness.light,
    ink: Color(0xFF1A1A1A),
    paper: Color(0xFFFFFFFF),
    blue: Color(0xFF334155),
    warm: Color(0xFFB91C1C),
    warmSoft: Color(0xFFF5F5F5),
    green: Color(0xFF15803D),
    successSoft: Color(0xFFEAF5EE),
    dangerSoft: Color(0xFFFBEAEA),
    warningSoft: Color(0xFFF8F1E7),
    highlight: Color(0xFF2563EB),
    lemon: Color(0xFFF5F5F5),
    line: Color(0xFFE5E5E5),
    muted: Color(0xFF737373),
    mutedStrong: Color(0xFF525252),
    warning: Color(0xFF737373),
    info: Color(0xFF737373),
    infoSoft: Color(0xFFF5F5F5),
    surface: Color(0xFFFFFFFF),
    inset: Color(0xFFF5F5F5),
    overlaySurface: Color(0xFF1A1A1A),
    overlayForeground: Color(0xFFFFFFFF),
  );

  /// Slate-dark surfaces, hairline borders, legible secondary text, and
  /// balanced semantic soft fills — same roles as [light], higher contrast.
  static const dark = FannyColors(
    brightness: Brightness.dark,
    ink: Color(0xFFF5F5F5),
    paper: Color(0xFF171717),
    blue: Color(0xFFE5E5E5),
    warm: Color(0xFFF87171),
    warmSoft: Color(0xFF262626),
    green: Color(0xFF4ADE80),
    successSoft: Color(0xFF14301F),
    dangerSoft: Color(0xFF3A1717),
    warningSoft: Color(0xFF3A2E1A),
    highlight: Color(0xFF60A5FA),
    lemon: Color(0xFF262626),
    line: Color(0xFF333333),
    muted: Color(0xFFA3A3A3),
    mutedStrong: Color(0xFFD4D4D4),
    warning: Color(0xFFA3A3A3),
    info: Color(0xFFA3A3A3),
    infoSoft: Color(0xFF262626),
    surface: Color(0xFF171717),
    inset: Color(0xFF262626),
    overlaySurface: Color(0xFF1A1A1A),
    overlayForeground: Color(0xFFFFFFFF),
  );

  static FannyColors forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Fanny's own look — light and dark, never the host's theme.
///
/// Fanny is a tool a tester opens *over* someone else's app. Until 1.6.0
/// there was a `FannyTheme` beside this: fifteen colors a host could
/// override, a dark `terminal` preset switchable at run time, and a hook for
/// the host's own dialog. Host overrides are gone. Two fixed palettes remain
/// so Fanny still looks like itself in every app, while tracking platform
/// brightness via [of] / [chromeOf].
///
/// The static color constants match the light palette and stay for callers
/// that do not have a [BuildContext]. Prefer [of] inside widgets.
///
/// The host still owns everything that matters to a *flow*: finders,
/// handlers, localisation, navigation and the catalog. See `doc/host-hooks.md`.
abstract final class FannyPalette {
  /// Text and icons (light). Prefer [FannyColors.ink] from [of].
  static const ink = Color(0xFF1A1A1A);

  /// The page behind everything (light).
  static const paper = Color(0xFFFFFFFF);

  /// Primary actions and the selected state (light).
  static const blue = Color(0xFF334155);

  /// Failure (light).
  static const warm = Color(0xFFB91C1C);

  /// The tint behind a failure (light).
  static const warmSoft = Color(0xFFF5F5F5);

  /// Success (light).
  static const green = Color(0xFF15803D);

  /// Soft fill behind a success status badge (light).
  static const successSoft = Color(0xFFEAF5EE);

  /// Soft fill behind a failure status badge (light).
  static const dangerSoft = Color(0xFFFBEAEA);

  /// Soft fill for write / mutating flow tags (light).
  static const warningSoft = Color(0xFFF8F1E7);

  /// High-contrast live target ring (reads on dark and light hosts).
  static const highlight = Color(0xFF2563EB);

  /// The tint behind a highlight (light).
  static const lemon = Color(0xFFF5F5F5);

  /// Borders and dividers (light).
  static const line = Color(0xFFE5E5E5);

  /// Secondary text (light).
  static const muted = Color(0xFF737373);

  /// Secondary text that still has to be read (light).
  static const mutedStrong = Color(0xFF525252);

  /// Something worth saying, short of a failure (light).
  static const warning = Color(0xFF737373);

  /// Information, and the origin chip (light).
  static const info = Color(0xFF737373);

  /// The tint behind information (light).
  static const infoSoft = Color(0xFFF5F5F5);

  /// Panels and cards (light).
  static const surface = Color(0xFFFFFFFF);

  /// Recessed rows: params, curl, logs (light).
  static const inset = Color(0xFFF5F5F5);

  /// The HUD bar, which sits over the app rather than in a page of its own.
  static const overlaySurface = ink;

  /// Text on [overlaySurface].
  static const overlayForeground = paper;

  /// Panel and card corner radius.
  static const double radius = 6.0;

  /// Compact control radius: badges, buttons, chips.
  static const double radiusCompact = 4.0;

  /// Same as [radiusCompact]; kept for callers that used pill chips.
  static const double radiusPill = radiusCompact;

  static const double borderWidth = 1.0;

  /// Elevation is off. The HUD may use a short shadow locally.
  static const bool useElevation = false;

  static const String monoFontFamily = 'monospace';

  /// Light by default; widgets should use [of] for the active brightness.
  static const brightness = Brightness.light;

  /// Colors for the host platform brightness.
  static FannyColors of(BuildContext context) =>
      forBrightness(MediaQuery.platformBrightnessOf(context));

  static FannyColors forBrightness(Brightness brightness) =>
      FannyColors.forBrightness(brightness);

  /// Fanny's Material chrome for the current platform brightness.
  static ThemeData chromeOf(BuildContext context) =>
      chromeFor(MediaQuery.platformBrightnessOf(context));

  /// Fanny's Material chrome for an explicit brightness.
  static ThemeData chromeFor(Brightness brightness) {
    final colors = forBrightness(brightness);
    return ThemeData(
      useMaterial3: true,
      brightness: colors.brightness,
      scaffoldBackgroundColor: colors.paper,
      colorScheme: ColorScheme(
        brightness: colors.brightness,
        primary: colors.blue,
        onPrimary: colors.paper,
        secondary: colors.blue,
        onSecondary: colors.paper,
        error: colors.warm,
        onError: colors.paper,
        surface: colors.paper,
        onSurface: colors.ink,
      ),
      dividerColor: colors.line,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.paper,
        foregroundColor: colors.ink,
        elevation: 0,
      ),
    );
  }

  /// Light chrome — kept for API compatibility. Prefer [chromeOf].
  static ThemeData get chrome => chromeFor(Brightness.light);

  /// Compact run duration for list rows: `420ms`, `1.4s`, `1m 12s`.
  static String formatCompactDuration(Duration duration) {
    final ms = duration.inMilliseconds;
    if (ms < 1000) return '${ms}ms';
    if (duration.inMinutes < 1) {
      final seconds = ms / 1000;
      final label = seconds >= 10
          ? seconds.toStringAsFixed(0)
          : seconds.toStringAsFixed(1);
      // Trim trailing .0 from whole seconds under 10 (e.g. 1.0 → 1).
      final trimmed = label.endsWith('.0')
          ? label.substring(0, label.length - 2)
          : label;
      return '${trimmed}s';
    }
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes}m ${seconds}s';
  }
}

abstract final class FannyStyles {
  static const bodySmall = TextStyle(fontSize: 12, height: 1.35);
  static const bodyMedium = TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const title = TextStyle(
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
  static const headline = TextStyle(
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(fontSize: 12, height: 1.3);
  static const captionStrong = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  /// Row labels and short prose.
  static const proseSmall = TextStyle(fontSize: 13, height: 1.35);

  /// Ids, params, curl, and logs.
  static const mono = TextStyle(
    fontSize: 12,
    height: 1.4,
    fontFamily: 'monospace',
  );
}

void showFannyNotice(
  BuildContext context, {
  required String title,
  Duration duration = const Duration(seconds: 2),
}) {
  final colors = FannyPalette.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        title,
        style: FannyStyles.proseSmall.copyWith(color: colors.paper),
      ),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      ),
    ),
  );
}

Future<T?> showFannySheet<T>({
  required BuildContext context,
  required Widget body,
  VoidCallback? onClose,
}) {
  final colors = FannyPalette.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(FannyPalette.radius),
      ),
    ),
    builder: (context) => body,
  ).whenComplete(() => onClose?.call());
}

class FannyDialog extends StatelessWidget {
  const FannyDialog({
    super.key,
    required this.titleText,
    this.bodyText,
    this.body,
    required this.primaryButtonText,
    this.secondaryButtonText,
    this.onTapPrimaryButton,
    this.onTapSecondaryButton,
    this.maxWidth = 420,
  });

  final String titleText;
  final String? bodyText;
  final Widget? body;
  final String primaryButtonText;
  final String? secondaryButtonText;
  final VoidCallback? onTapPrimaryButton;
  final VoidCallback? onTapSecondaryButton;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final base = Theme.of(context);
    final radius = BorderRadius.circular(FannyPalette.radius);
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: BorderSide(color: colors.line),
    );
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: colors.blue),
      ),
      child: AlertDialog(
        backgroundColor: colors.paper,
        shape: shape,
        title: Text(
          titleText,
          style: FannyStyles.title.copyWith(color: colors.ink),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child:
              body ??
              Text(
                bodyText ?? '',
                style: FannyStyles.proseSmall.copyWith(color: colors.ink),
              ),
        ),
        actions: [
          if (secondaryButtonText != null)
            TextButton(
              onPressed: onTapSecondaryButton,
              style: TextButton.styleFrom(foregroundColor: colors.muted),
              child: Text(secondaryButtonText!),
            ),
          FilledButton(
            onPressed: onTapPrimaryButton,
            style: FilledButton.styleFrom(
              backgroundColor: colors.blue,
              foregroundColor: colors.paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
              ),
              elevation: 0,
            ),
            child: Text(primaryButtonText),
          ),
        ],
      ),
    );
  }
}

class FannyAction extends StatelessWidget {
  const FannyAction({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.filled = true,
  });

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final label = Text(text);
    final child = icon == null
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16),
                const SizedBox(width: 6),
              ],
              Flexible(child: label),
            ],
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
    );

    if (filled) {
      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.blue,
          foregroundColor: colors.paper,
          disabledBackgroundColor: colors.line,
          shape: shape,
          elevation: 0,
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        side: BorderSide(color: colors.line),
        shape: shape,
      ),
      child: child,
    );
  }
}
