import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import '../../app/app_navigator.dart';
import '../../app/app_state.dart';
import '../../app/app_theme.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';
import 'demo_launch_feedback.dart';

/// Failure-lab scenarios the Field desk "Break the app" sheet can start.
enum BreakAppFault {
  brokenLayout,
  flakySync,
  offline,
}

extension BreakAppFaultX on BreakAppFault {
  String get flowId => switch (this) {
    BreakAppFault.brokenLayout => 'audit_overflow',
    BreakAppFault.flakySync => 'flaky_sync',
    BreakAppFault.offline => 'offline_recovery',
  };

  String get titleKey => switch (this) {
    BreakAppFault.brokenLayout => 'break.brokenLayout',
    BreakAppFault.flakySync => 'break.flakySync',
    BreakAppFault.offline => 'break.offline',
  };

  String get hintKey => switch (this) {
    BreakAppFault.brokenLayout => 'break.brokenLayoutHint',
    BreakAppFault.flakySync => 'break.flakySyncHint',
    BreakAppFault.offline => 'break.offlineHint',
  };

  String get optionKey => switch (this) {
    BreakAppFault.brokenLayout => 'breakFaultBrokenLayout',
    BreakAppFault.flakySync => 'breakFaultFlakySync',
    BreakAppFault.offline => 'breakFaultOffline',
  };

  String get iconName => switch (this) {
    BreakAppFault.brokenLayout => 'warning',
    BreakAppFault.flakySync => 'refresh',
    BreakAppFault.offline => 'offline',
  };

  /// Arms the matching Settings lab switch before the flow starts.
  void armLabSwitch() {
    switch (this) {
      case BreakAppFault.brokenLayout:
        AppState.labBrokenLayout.value = true;
      case BreakAppFault.flakySync:
        AppState.labFlakySync.value = true;
      case BreakAppFault.offline:
        AppState.labOffline.value = true;
    }
  }
}

/// Compact header control that opens the failure-lab picker.
class BreakTheAppButton extends StatelessWidget {
  const BreakTheAppButton({
    super.key,
    this.compactLabel = false,
    this.expand = false,
  });

  static const buttonKey = ValueKey<String>('breakTheAppButton');

  /// When true, use the short label so the shell app bar stays tidy.
  final bool compactLabel;

  final bool expand;

  @override
  Widget build(BuildContext context) {
    return AppButton(
      key: buttonKey,
      label: t(
        compactLabel ? 'action.breakAppShort' : 'action.breakApp',
      ),
      iconName: 'warning',
      variant: AppButtonVariant.ghost,
      compact: true,
      expand: expand,
      onPressed: () => showBreakTheAppPicker(context),
    );
  }
}

/// True when any of the three deliberate fault switches is on.
bool get hasActiveLabFault =>
    AppState.labBrokenLayout.value ||
    AppState.labFlakySync.value ||
    AppState.labOffline.value;

/// Clears the three failure-lab switches (host catalog is left alone).
void resetLabFaultSwitches() {
  AppState.labBrokenLayout.value = false;
  AppState.labFlakySync.value = false;
  AppState.labOffline.value = false;
}

/// Opens the failure-lab picker: bottom sheet on phones, dialog on wide.
Future<void> showBreakTheAppPicker(BuildContext context) {
  final wide = MediaQuery.sizeOf(context).width >= 600;
  if (wide) {
    return showDialog<void>(
      context: context,
      builder: (context) => const _BreakTheAppDialog(),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => const _BreakTheAppSheet(),
  );
}

class _BreakTheAppDialog extends StatelessWidget {
  const _BreakTheAppDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppTokens.border,
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: const _BreakTheAppBody(padded: true),
      ),
    );
  }
}

class _BreakTheAppSheet extends StatelessWidget {
  const _BreakTheAppSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: const _BreakTheAppBody(padded: true),
      ),
    );
  }
}

class _BreakTheAppBody extends StatefulWidget {
  const _BreakTheAppBody({required this.padded});

  final bool padded;

  @override
  State<_BreakTheAppBody> createState() => _BreakTheAppBodyState();
}

class _BreakTheAppBodyState extends State<_BreakTheAppBody> {
  BreakAppFault? _launching;

  Future<void> _onSelect(BreakAppFault fault) async {
    if (_launching != null) return;
    setState(() => _launching = fault);
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
    await launchBreakAppFault(fault);
    if (mounted) setState(() => _launching = null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = Column(
      key: const ValueKey('breakTheAppSheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t('break.title'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t('break.subtitle'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        const SizedBox(height: AppTokens.gap),
        for (final fault in BreakAppFault.values) ...[
          _FaultOption(
            fault: fault,
            busy: _launching == fault,
            enabled: _launching == null,
            onTap: () => _onSelect(fault),
          ),
          if (fault != BreakAppFault.values.last)
            const SizedBox(height: AppTokens.gapSmall),
        ],
        AnimatedBuilder(
          animation: Listenable.merge([
            AppState.labBrokenLayout,
            AppState.labFlakySync,
            AppState.labOffline,
          ]),
          builder: (context, _) {
            if (!hasActiveLabFault) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: AppTokens.gap),
              child: AppButton(
                key: const ValueKey('breakLabReset'),
                label: t('break.reset'),
                variant: AppButtonVariant.secondary,
                compact: true,
                expand: true,
                onPressed: _launching != null
                    ? null
                    : () {
                        resetLabFaultSwitches();
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Text(
          t('break.footer'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
            fontSize: 11,
            height: 1.35,
          ),
        ),
      ],
    );

    if (!widget.padded) return content;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: content,
    );
  }
}

class _FaultOption extends StatelessWidget {
  const _FaultOption({
    required this.fault,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final BreakAppFault fault;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AppPalette.of(context);
    final icon = AppIcons.byName(fault.iconName) ?? Icons.warning_amber_outlined;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: AppTokens.borderSmall,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey(fault.optionKey),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.warning.withValues(alpha: 0.14),
                  borderRadius: AppTokens.borderSmall,
                ),
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(icon, size: 18, color: palette.warning),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t(fault.titleKey),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t(fault.hintKey),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.play_arrow_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Arms the lab switch and launches the matching flow in Follow pace.
@visibleForTesting
Future<void> launchBreakAppFault(BreakAppFault fault) async {
  DemoLaunchFeedback.show();
  fault.armLabSwitch();

  UiFlowConfig.pace.value = UiFlowPace.follow;
  UiFlowConfig.showGhostFinger.value = true;

  try {
    if (FlowCatalog.byId(fault.flowId) == null) {
      await FlowCatalogLoader.load();
    }
  } catch (error) {
    debugPrint('Break the app: catalog load failed: $error');
    DemoLaunchFeedback.hide();
    return;
  }

  final flow = FlowCatalog.byId(fault.flowId);
  if (flow == null) {
    debugPrint('Break the app: ${fault.flowId} is not in the catalog');
    DemoLaunchFeedback.hide();
    return;
  }

  final overlay = appNavigatorKey.currentState?.overlay;
  final launchContext = overlay?.context;
  if (overlay == null ||
      !overlay.mounted ||
      launchContext == null ||
      !launchContext.mounted) {
    debugPrint('Break the app: no Overlay context to launch from');
    DemoLaunchFeedback.hide();
    return;
  }

  try {
    final running = UiFlowLauncher.launch(context: launchContext, flow: flow);
    if (UiFlowLauncher.isActive) {
      DemoLaunchFeedback.hide();
    }
    await running;
  } catch (error, stack) {
    debugPrint('Break the app: launch failed: $error\n$stack');
  } finally {
    DemoLaunchFeedback.hide();
  }
}
