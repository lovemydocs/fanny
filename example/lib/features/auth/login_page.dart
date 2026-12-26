import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/design.dart';
import '../../l10n/app_strings.dart';
import '../demo/break_the_app.dart';
import '../demo/demo_start.dart';

const demoEmail = 'ada@field.test';
const demoPassword = 'field-note';

const _finishJobSnippet = '''
{
  "id": "finish_job",
  "name": "Finish job",
  "steps": [
    { "action": "app.resetBoard" },
    { "action": "ui.runFlow",
      "params": { "flowId": "sign_in" } },
    { "action": "ui.runFlow",
      "params": { "flowId": "add_job",
                  "fromKey": "jobBoiler" } },
    { "action": "ui.selectOption",
      "params": { "key": "siteField",
                  "text": "Oak St" } },
    { "action": "ui.tap",
      "params": { "key": "doneButton" } },
    { "action": "ui.confirmDialog" },
    { "action": "ui.readText",
      "params": { "key": "doneLabel" } }
  ]
}
''';

/// Sign-in screen. Keys (`emailField`, `passwordField`, `signInButton`,
/// `loginError`) are the ones the `sign_in`, `login_missing` and
/// `login_wrong` flows rely on.
class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onSignedIn,
    required this.onOpenFlows,
  });

  final VoidCallback onSignedIn;
  final VoidCallback onOpenFlows;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    if (password != demoPassword) {
      setState(() => _error = 'Wrong password.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onSignedIn();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder<bool>(
          valueListenable: DemoStartSession.available,
          builder: (context, demoAvailable, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 880;
                // Extra bottom inset while the demo starter card is up so
                // email / password / Sign in stay scrollable clear of it.
                final showDemoCard = demoAvailable &&
                    UiFlowConfig.pace.value != UiFlowPace.fast;
                final bottomInset =
                    showDemoCard ? DemoStartBanner.clearance : 24.0;
                final form = Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(24, 28, 24, bottomInset),
                        child: _form(context),
                      ),
                    ),
                  ),
                );
                if (!wide) return form;
                return Row(
                  children: [
                    Expanded(
                      child: Container(
                        color: scheme.surfaceContainerHighest,
                        padding: const EdgeInsets.fromLTRB(40, 48, 40, 40),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('app.title'),
                              style: theme.textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t('login.fannyLine'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: scheme.surface,
                                  borderRadius: AppTokens.border,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          'finish_job.json',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontFamily: 'monospace',
                                            color: scheme.primary,
                                          ),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: 'Copy snippet',
                                          onPressed: () async {
                                            await Clipboard.setData(
                                              const ClipboardData(
                                                text: _finishJobSnippet,
                                              ),
                                            );
                                          },
                                          icon: Icon(
                                            Icons.copy_outlined,
                                            size: 16,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Expanded(
                                      child: SingleChildScrollView(
                                        child: Text(
                                          _finishJobSnippet.trimRight(),
                                          style: TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 12,
                                            height: 1.45,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(child: form),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t('app.title'), style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(
          t('login.fannyLine'),
          style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
        ),
        const SizedBox(height: 22),
        AppButton(
          key: const ValueKey('openAutomationsButton'),
          label: t('action.launchDemo'),
          iconName: 'flows',
          expand: true,
          onPressed: widget.onOpenFlows,
        ),
        const SizedBox(height: 8),
        Text(
          t('hint.automations'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        const BreakTheAppButton(expand: true),
        const SizedBox(height: 28),
        Text(t('action.signIn'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          t('login.signInHint'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        AppField(
          fieldKey: 'emailField',
          label: t('field.email'),
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: AppTokens.gapSmall),
        AppField(
          fieldKey: 'passwordField',
          label: t('field.password'),
          controller: _passwordController,
          obscureText: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _signIn(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            key: const ValueKey('loginError'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.error,
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppButton(
          key: const ValueKey('signInButton'),
          label: t('action.signIn'),
          variant: AppButtonVariant.secondary,
          expand: true,
          loading: _busy,
          onPressed: _signIn,
        ),
        const SizedBox(height: 14),
        Text(
          '$demoEmail / $demoPassword',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
