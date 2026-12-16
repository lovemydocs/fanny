import 'package:flutter/material.dart';

/// Named skins for Fanny's own UI.
///
/// [paper] is the default light chrome. [terminal] is the same layout in dark
/// neutrals (not a separate brand). Hosts choose with [FannyTheme.setPreset].
enum FannyThemePreset { paper, terminal }

/// Host-overridable colors and dialog chrome for Fanny's own UI.
///
/// Defaults keep Fanny host-agnostic. Call [apply] (or set fields) from the
/// host before opening [FlowRunnerPage]. Hosts may call [setPreset] once at
/// startup; there is no in-runner switcher.
abstract final class FannyTheme {
  static Color ink = _PaperDefaults.ink;
  static Color paper = _PaperDefaults.paper;
  static Color primary = _PaperDefaults.primary;
  static Color warm = _PaperDefaults.warm;
  static Color warmSoft = _PaperDefaults.warmSoft;
  static Color green = _PaperDefaults.green;
  static Color lemon = _PaperDefaults.lemon;
  static Color line = _PaperDefaults.line;
  static Color muted = _PaperDefaults.muted;
  static Color mutedStrong = _PaperDefaults.mutedStrong;
  static Color warning = _PaperDefaults.warning;
  static Color info = _PaperDefaults.info;
  static Color infoSoft = _PaperDefaults.infoSoft;
  static Color surface = _PaperDefaults.surface;
  static Color inset = _PaperDefaults.inset;

  /// Snapshot of host (or default) colors for the paper preset.
  static Color _hostInk = _PaperDefaults.ink;
  static Color _hostPaper = _PaperDefaults.paper;
  static Color _hostPrimary = _PaperDefaults.primary;
  static Color _hostWarm = _PaperDefaults.warm;
  static Color _hostWarmSoft = _PaperDefaults.warmSoft;
  static Color _hostGreen = _PaperDefaults.green;
  static Color _hostLemon = _PaperDefaults.lemon;
  static Color _hostLine = _PaperDefaults.line;
  static Color _hostMuted = _PaperDefaults.muted;
  static Color _hostMutedStrong = _PaperDefaults.mutedStrong;
  static Color _hostWarning = _PaperDefaults.warning;
  static Color _hostInfo = _PaperDefaults.info;
  static Color _hostInfoSoft = _PaperDefaults.infoSoft;
  static Color _hostSurface = _PaperDefaults.surface;
  static Color _hostInset = _PaperDefaults.inset;

  /// When set, Fanny confirmation dialogs use this widget instead of Material
  /// [AlertDialog]. Map to the host design-system dialog.
  static FannyDialogBuilder? dialogBuilder;

  static final ValueNotifier<FannyThemePreset> presetNotifier =
      ValueNotifier<FannyThemePreset>(FannyThemePreset.paper);

  static FannyThemePreset get preset => presetNotifier.value;

  static bool get isTerminal => preset == FannyThemePreset.terminal;

  static Brightness get brightness =>
      isTerminal ? Brightness.dark : Brightness.light;

  /// Panel / card corner radius.
  static double get radius => 6.0;

  /// Compact control radius (badges, buttons).
  static double get radiusCompact => 4.0;

  /// Same as [radiusCompact]; kept for callers that used pill chips.
  static double get radiusPill => radiusCompact;

  static double get borderWidth => 1.0;

  /// Elevation is off; the HUD may use a short shadow locally.
  static bool get useElevation => false;

  static String? get monoFontFamily => 'monospace';

  /// Overlay HUD: dark bar on paper; panel surface on terminal.
  static Color get overlaySurface => isTerminal ? surface : ink;

  static Color get overlayForeground => isTerminal ? ink : paper;

  /// Switches skin for the current session and notifies listeners.
  static void setPreset(FannyThemePreset value) {
    if (presetNotifier.value == value) return;
    presetNotifier.value = value;
    _paintActivePreset();
  }

  /// Applies a color set (and optionally a dialog builder) in one call.
  ///
  /// Host colors are stored as the paper snapshot. When the active preset is
  /// paper they paint immediately; when terminal is active they wait until
  /// the user switches back.
  static void apply({
    Color? ink,
    Color? paper,
    Color? primary,
    Color? warm,
    Color? warmSoft,
    Color? green,
    Color? lemon,
    Color? line,
    Color? muted,
    Color? mutedStrong,
    Color? warning,
    Color? info,
    Color? infoSoft,
    Color? surface,
    Color? inset,
    FannyDialogBuilder? dialogBuilder,
    bool clearDialogBuilder = false,
  }) {
    if (ink != null) _hostInk = ink;
    if (paper != null) _hostPaper = paper;
    if (primary != null) _hostPrimary = primary;
    if (warm != null) _hostWarm = warm;
    if (warmSoft != null) _hostWarmSoft = warmSoft;
    if (green != null) _hostGreen = green;
    if (lemon != null) _hostLemon = lemon;
    if (line != null) _hostLine = line;
    if (muted != null) _hostMuted = muted;
    if (mutedStrong != null) _hostMutedStrong = mutedStrong;
    if (warning != null) _hostWarning = warning;
    if (info != null) _hostInfo = info;
    if (infoSoft != null) _hostInfoSoft = infoSoft;
    if (surface != null) {
      _hostSurface = surface;
    } else if (paper != null) {
      _hostSurface = paper;
    }
    if (inset != null) {
      _hostInset = inset;
    } else if (line != null) {
      _hostInset = line.withValues(alpha: 0.35);
    }
    if (clearDialogBuilder) {
      FannyTheme.dialogBuilder = null;
    } else if (dialogBuilder != null) {
      FannyTheme.dialogBuilder = dialogBuilder;
    }
    if (!isTerminal) {
      _paintPaper();
    }
  }

  static void _paintActivePreset() {
    if (isTerminal) {
      _paintTerminal();
    } else {
      _paintPaper();
    }
  }

  static void _paintPaper() {
    ink = _hostInk;
    paper = _hostPaper;
    primary = _hostPrimary;
    warm = _hostWarm;
    warmSoft = _hostWarmSoft;
    green = _hostGreen;
    lemon = _hostLemon;
    line = _hostLine;
    muted = _hostMuted;
    mutedStrong = _hostMutedStrong;
    warning = _hostWarning;
    info = _hostInfo;
    infoSoft = _hostInfoSoft;
    surface = _hostSurface;
    inset = _hostInset;
  }

  static void _paintTerminal() {
    ink = _TerminalDefaults.ink;
    paper = _TerminalDefaults.paper;
    primary = _TerminalDefaults.primary;
    warm = _TerminalDefaults.warm;
    warmSoft = _TerminalDefaults.warmSoft;
    green = _TerminalDefaults.green;
    lemon = _TerminalDefaults.lemon;
    line = _TerminalDefaults.line;
    muted = _TerminalDefaults.muted;
    mutedStrong = _TerminalDefaults.mutedStrong;
    warning = _TerminalDefaults.warning;
    info = _TerminalDefaults.info;
    infoSoft = _TerminalDefaults.infoSoft;
    surface = _TerminalDefaults.surface;
    inset = _TerminalDefaults.inset;
  }
}

abstract final class _PaperDefaults {
  static const ink = Color(0xFF1A1A1A);
  static const paper = Color(0xFFFFFFFF);
  static const primary = Color(0xFF334155);
  static const warm = Color(0xFFB91C1C);
  static const warmSoft = Color(0xFFF5F5F5);
  static const green = Color(0xFF15803D);
  static const lemon = Color(0xFFF5F5F5);
  static const line = Color(0xFFE5E5E5);
  static const muted = Color(0xFF737373);
  static const mutedStrong = Color(0xFF525252);
  static const warning = Color(0xFF737373);
  static const info = Color(0xFF737373);
  static const infoSoft = Color(0xFFF5F5F5);
  static const surface = Color(0xFFFFFFFF);
  static const inset = Color(0xFFF5F5F5);
}

/// Dark neutrals for the terminal preset (same roles as paper).
abstract final class _TerminalDefaults {
  static const paper = Color(0xFF141414);
  static const surface = Color(0xFF1F1F1F);
  static const inset = Color(0xFF0F0F0F);
  static const ink = Color(0xFFE5E5E5);
  static const primary = Color(0xFF94A3B8);
  static const green = Color(0xFF4ADE80);
  static const warm = Color(0xFFF87171);
  static const warmSoft = Color(0xFF262626);
  static const warning = Color(0xFFA3A3A3);
  static const lemon = Color(0xFF262626);
  static const info = Color(0xFFA3A3A3);
  static const infoSoft = Color(0xFF262626);
  static const line = Color(0xFF404040);
  static const muted = Color(0xFFA3A3A3);
  static const mutedStrong = Color(0xFFD4D4D4);
}

/// Spec passed to [FannyTheme.dialogBuilder].
final class FannyDialogSpec {
  const FannyDialogSpec({
    required this.titleText,
    this.bodyText,
    this.body,
    required this.primaryButtonText,
    this.secondaryButtonText,
    this.onTapPrimaryButton,
    this.onTapSecondaryButton,
    this.cancelableDialog = false,
    this.maxWidth = 420,
  });

  final String titleText;
  final String? bodyText;
  final Widget? body;
  final String primaryButtonText;
  final String? secondaryButtonText;
  final VoidCallback? onTapPrimaryButton;
  final VoidCallback? onTapSecondaryButton;
  final bool cancelableDialog;
  final double maxWidth;
}

typedef FannyDialogBuilder = Widget Function(FannyDialogSpec spec);

/// Live palette used across Fanny UI. Values come from [FannyTheme].
abstract final class FannyPalette {
  static Color get ink => FannyTheme.ink;
  static Color get paper => FannyTheme.paper;
  static Color get blue => FannyTheme.primary;
  static Color get warm => FannyTheme.warm;
  static Color get warmSoft => FannyTheme.warmSoft;
  static Color get green => FannyTheme.green;
  static Color get lemon => FannyTheme.lemon;
  static Color get line => FannyTheme.line;
  static Color get muted => FannyTheme.muted;
  static Color get mutedStrong => FannyTheme.mutedStrong;
  static Color get warning => FannyTheme.warning;
  static Color get info => FannyTheme.info;
  static Color get infoSoft => FannyTheme.infoSoft;
  static Color get surface => FannyTheme.surface;
  static Color get inset => FannyTheme.inset;
  static Color get overlaySurface => FannyTheme.overlaySurface;
  static Color get overlayForeground => FannyTheme.overlayForeground;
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

/// Rebuilds [builder] whenever [FannyTheme.presetNotifier] changes.
class FannyThemeBuilder extends StatelessWidget {
  const FannyThemeBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, FannyThemePreset preset) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<FannyThemePreset>(
      valueListenable: FannyTheme.presetNotifier,
      builder: (context, preset, _) => builder(context, preset),
    );
  }
}

void showFannyNotice(
  BuildContext context, {
  required String title,
  Duration duration = const Duration(seconds: 2),
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        title,
        style: FannyStyles.proseSmall.copyWith(color: FannyPalette.paper),
      ),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: FannyPalette.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
      ),
    ),
  );
}

Future<T?> showFannySheet<T>({
  required BuildContext context,
  required Widget body,
  VoidCallback? onClose,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: FannyPalette.paper,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(FannyTheme.radius),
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
    this.cancelableDialog = false,
    this.maxWidth = 420,
  });

  final String titleText;
  final String? bodyText;
  final Widget? body;
  final String primaryButtonText;
  final String? secondaryButtonText;
  final VoidCallback? onTapPrimaryButton;
  final VoidCallback? onTapSecondaryButton;
  final bool cancelableDialog;
  final double maxWidth;

  FannyDialogSpec get _spec => FannyDialogSpec(
    titleText: titleText,
    bodyText: bodyText,
    body: body,
    primaryButtonText: primaryButtonText,
    secondaryButtonText: secondaryButtonText,
    onTapPrimaryButton: onTapPrimaryButton,
    onTapSecondaryButton: onTapSecondaryButton,
    cancelableDialog: cancelableDialog,
    maxWidth: maxWidth,
  );

  @override
  Widget build(BuildContext context) {
    final builder = FannyTheme.dialogBuilder;
    // Host builders are for text confirmations (Reset, etc.). Rich bodies
    // such as the Run All summary keep the Material dialog so layout works.
    if (builder != null && body == null) {
      return builder(_spec);
    }

    final base = Theme.of(context);
    final radius = BorderRadius.circular(FannyTheme.radius);
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: BorderSide(color: FannyPalette.line),
    );
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: FannyTheme.primary),
      ),
      child: AlertDialog(
        backgroundColor: FannyPalette.paper,
        shape: shape,
        title: Text(
          titleText,
          style: FannyStyles.title.copyWith(color: FannyPalette.ink),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child:
              body ??
              Text(
                bodyText ?? '',
                style: FannyStyles.proseSmall.copyWith(color: FannyPalette.ink),
              ),
        ),
        actions: [
          if (secondaryButtonText != null)
            TextButton(
              onPressed: onTapSecondaryButton,
              style: TextButton.styleFrom(foregroundColor: FannyPalette.muted),
              child: Text(secondaryButtonText!),
            ),
          FilledButton(
            onPressed: onTapPrimaryButton,
            style: FilledButton.styleFrom(
              backgroundColor: FannyPalette.blue,
              foregroundColor: FannyPalette.paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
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
    this.keycap,
  });

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;

  /// Optional keycap letter shown beside the label on the terminal preset.
  final String? keycap;

  @override
  Widget build(BuildContext context) {
    final showKeycap =
        FannyTheme.isTerminal && keycap != null && keycap!.isNotEmpty;
    final label = Text(text);
    final child = icon == null && !showKeycap
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16),
                const SizedBox(width: 6),
              ],
              Flexible(child: label),
              if (showKeycap) ...[
                const SizedBox(width: 8),
                _Keycap(label: keycap!),
              ],
            ],
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
    );

    if (filled) {
      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: FannyPalette.blue,
          foregroundColor: FannyPalette.paper,
          disabledBackgroundColor: FannyPalette.line,
          shape: shape,
          elevation: 0,
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: FannyPalette.ink,
        side: BorderSide(color: FannyPalette.line),
        shape: shape,
      ),
      child: child,
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: FannyPalette.inset,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: FannyPalette.line),
      ),
      child: Text(
        label,
        style: FannyStyles.mono.copyWith(
          fontSize: 10,
          color: FannyPalette.muted,
        ),
      ),
    );
  }
}
