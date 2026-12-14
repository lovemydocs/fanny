import 'package:flutter/material.dart';
import 'package:fanny/src/ui/fanny_palette.dart';

/// Host-supplied context for human prompt dialogs (`ui.confirm` / `ui.ask`).
///
/// [UiFlowLauncher] wires the overlay context for live UI flows. The runner
/// page wires its own context when a `mw` flow runs inside Fanny.
typedef HumanPromptContextResolver = BuildContext? Function();

/// Pauses a flow and asks the person watching the app.
///
/// Unlike `ui.confirmDialog` (which taps an app dialog), these steps open a
/// Fanny dialog and wait for a human answer.
abstract final class HumanPrompt {
  /// Returns a [BuildContext] that can host [showDialog], or null when no
  /// host has installed a resolver.
  static HumanPromptContextResolver? contextResolver;

  static BuildContext _requireContext() {
    final context = contextResolver?.call();
    if (context == null || !context.mounted) {
      throw StateError(
        'ui.confirm / ui.ask need a host context. '
        'Run the flow from the Fanny HUD or FlowRunnerPage.',
      );
    }
    return context;
  }

  /// Shows a yes/no check. Yes continues; No (or dismiss) throws.
  static Future<Map<String, dynamic>> confirm(
    Map<String, dynamic> params,
  ) async {
    final message = params['message'] as String?;
    if (message == null || message.isEmpty) {
      throw ArgumentError('message is required for ui.confirm');
    }
    final title = (params['title'] as String?)?.trim();
    final yes = (params['yes'] as String?)?.trim();
    final no = (params['no'] as String?)?.trim();
    final context = _requireContext();

    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => FannyDialog(
        titleText: (title == null || title.isEmpty) ? 'Check this' : title,
        bodyText: message,
        primaryButtonText: (yes == null || yes.isEmpty) ? 'Yes' : yes,
        secondaryButtonText: (no == null || no.isEmpty) ? 'No' : no,
        cancelableDialog: true,
        onTapPrimaryButton: () => Navigator.of(dialogContext).pop(true),
        onTapSecondaryButton: () => Navigator.of(dialogContext).pop(false),
      ),
    );

    if (accepted != true) {
      throw StateError('Declined');
    }
    return {'status': 'ok', 'action': 'confirm', 'accepted': true};
  }

  /// Shows a text prompt. Continue returns the trimmed value; Cancel throws.
  static Future<Map<String, dynamic>> ask(Map<String, dynamic> params) async {
    final message = params['message'] as String?;
    if (message == null || message.isEmpty) {
      throw ArgumentError('message is required for ui.ask');
    }
    final title = (params['title'] as String?)?.trim();
    final hint = params['hint'] as String?;
    final initial = params['initial'] as String? ?? '';
    final context = _requireContext();

    final value = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => _AskDialog(
        titleText: (title == null || title.isEmpty) ? 'Fanny' : title,
        message: message,
        hint: hint,
        initial: initial,
      ),
    );

    if (value == null) {
      throw StateError('Cancelled');
    }
    return {'status': 'ok', 'action': 'ask', 'value': value};
  }
}

class _AskDialog extends StatefulWidget {
  const _AskDialog({
    required this.titleText,
    required this.message,
    required this.initial,
    this.hint,
  });

  final String titleText;
  final String message;
  final String initial;
  final String? hint;

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return FannyDialog(
      titleText: widget.titleText,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.message,
            style: FannyStyles.proseSmall.copyWith(color: FannyPalette.ink),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: widget.hint,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
                borderSide: BorderSide(color: FannyPalette.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
                borderSide: BorderSide(color: FannyPalette.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
                borderSide: BorderSide(color: FannyPalette.blue),
              ),
            ),
          ),
        ],
      ),
      primaryButtonText: 'Continue',
      secondaryButtonText: 'Cancel',
      cancelableDialog: true,
      onTapPrimaryButton: _submit,
      onTapSecondaryButton: () => Navigator.of(context).pop(),
    );
  }
}
