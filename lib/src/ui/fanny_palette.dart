import 'package:flutter/material.dart';

/// Named skins for Fanny's own UI.
///
/// [paper] is the default (host colors from [FannyTheme.apply], Material
/// chrome). [terminal] is Catppuccin Mocha with TUI chrome (lazygit / k9s /
/// btop). Session-only: reopening the app starts on [paper] again.
enum FannyThemePreset { paper, terminal }

/// Host-overridable colors and dialog chrome for Fanny's own UI.
///
/// Defaults keep Fanny host-agnostic. Call [apply] (or set fields) from the
/// host before opening [FlowRunnerPage]. Use [setPreset] from the runner to
/// switch skins without losing the host dialog builder.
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

  /// Card / panel corner radius.
  static double get radius => isTerminal ? 4.0 : 8.0;

  /// Compact control radius (chips, badges).
  static double get radiusCompact => isTerminal ? 4.0 : 10.0;

  /// Pill / chip radius. Terminal keeps a small square; paper keeps pills.
  static double get radiusPill => isTerminal ? 4.0 : 999.0;

  static double get borderWidth => 1.0;

  static bool get useElevation => !isTerminal;

  static String? get monoFontFamily => isTerminal ? 'monospace' : null;

  /// Overlay HUD: dark glass on paper (ink as surface); panel surface on
  /// terminal so roles match the console.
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
  static const ink = Color(0xFF1C2430);
  static const paper = Color(0xFFFFFFFF);
  static const primary = Color(0xFF1F6FEB);
  static const warm = Color(0xFFC2410C);
  static const warmSoft = Color(0xFFFFEDD5);
  static const green = Color(0xFF15803D);
  static const lemon = Color(0xFFFEF3C7);
  static const line = Color(0xFFE7E5E4);
  static const muted = Color(0xFF78716C);
  static const mutedStrong = Color(0xFF57534E);
  static const warning = Color(0xFFB45309);
  static const info = Color(0xFF0369A1);
  static const infoSoft = Color(0xFFE0F2FE);
  static const surface = Color(0xFFFFFFFF);
  static const inset = Color(0xFFF5F5F4);
}

/// Catppuccin Mocha tokens for the terminal preset.
abstract final class _TerminalDefaults {
  static const paper = Color(0xFF1E1E2E);
  static const surface = Color(0xFF313244);
  static const inset = Color(0xFF181825);
  static const ink = Color(0xFFCDD6F4);
  static const primary = Color(0xFF89B4FA);
  static const green = Color(0xFFA6E3A1);
  static const warm = Color(0xFFF38BA8);
  static const warmSoft = Color(0x33F38BA8);
  static const warning = Color(0xFFF9E2AF);
  static const lemon = Color(0x33F9E2AF);
  static const info = Color(0xFF89DCEB);
  static const infoSoft = Color(0x3389DCEB);
  static const line = Color(0xFF585B70);
  static const muted = Color(0xFFA6ADC8);
  static const mutedStrong = Color(0xFFBAC2DE);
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
    fontSize: 14,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const title = TextStyle(
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
  static const headline = TextStyle(
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(fontSize: 12, height: 1.3);
  static const captionStrong = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  /// Prose (names, descriptions) stays sans even on the terminal preset.
  static const proseSmall = TextStyle(fontSize: 13, height: 1.35);

  /// Ids, steps, curl, and logs on the terminal preset.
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

/// Compact Paper | Terminal control for the flow runner chrome.
class FannyThemeSwitcher extends StatelessWidget {
  const FannyThemeSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    return FannyThemeBuilder(
      builder: (context, preset) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: FannyTheme.isTerminal
                ? FannyPalette.inset
                : FannyPalette.paper,
            borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
            border: Border.all(
              color: FannyPalette.line,
              width: FannyTheme.borderWidth,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PresetChip(
                label: 'Paper',
                selected: preset == FannyThemePreset.paper,
                onTap: () => FannyTheme.setPreset(FannyThemePreset.paper),
              ),
              _PresetChip(
                label: 'Terminal',
                selected: preset == FannyThemePreset.terminal,
                onTap: () => FannyTheme.setPreset(FannyThemePreset.terminal),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? (FannyTheme.isTerminal ? FannyPalette.paper : FannyPalette.paper)
        : FannyPalette.muted;
    final bg = selected ? FannyPalette.blue : Colors.transparent;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(FannyTheme.radiusCompact - 1),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FannyTheme.radiusCompact - 1),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: FannyStyles.captionStrong.copyWith(
              color: selected ? fg : FannyPalette.muted,
              fontSize: 11,
              fontFamily: null,
            ),
          ),
        ),
      ),
    );
  }
}

void showFannyNotice(
  BuildContext context, {
  required String title,
  Duration duration = const Duration(seconds: 2),
}) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(title), duration: duration));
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
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: FannyTheme.primary),
      ),
      child: AlertDialog(
        backgroundColor: FannyTheme.isTerminal
            ? FannyPalette.surface
            : FannyPalette.paper,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: FannyTheme.isTerminal
              ? BorderSide(color: FannyPalette.line)
              : BorderSide.none,
        ),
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
              child: Text(secondaryButtonText!),
            ),
          FilledButton(
            onPressed: onTapPrimaryButton,
            style: FannyTheme.isTerminal
                ? FilledButton.styleFrom(
                    backgroundColor: FannyPalette.blue,
                    foregroundColor: FannyPalette.paper,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(FannyTheme.radius),
                    ),
                    elevation: 0,
                  )
                : null,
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
                Icon(icon, size: 18),
                const SizedBox(width: 6),
              ],
              label,
              if (showKeycap) ...[
                const SizedBox(width: 8),
                _Keycap(label: keycap!),
              ],
            ],
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FannyTheme.radius),
    );

    if (filled) {
      return FilledButton(
        onPressed: onPressed,
        style: FannyTheme.isTerminal
            ? FilledButton.styleFrom(
                backgroundColor: FannyPalette.blue,
                foregroundColor: FannyPalette.paper,
                disabledBackgroundColor: FannyPalette.line,
                shape: shape,
                elevation: 0,
              )
            : null,
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: FannyTheme.isTerminal
          ? OutlinedButton.styleFrom(
              foregroundColor: FannyPalette.ink,
              side: BorderSide(color: FannyPalette.line),
              shape: shape,
            )
          : null,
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
