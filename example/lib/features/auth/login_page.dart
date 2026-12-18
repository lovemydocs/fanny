import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../../l10n/app_strings.dart';

const demoEmail = 'ada@field.test';
const demoPassword = 'field-note';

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 880;
            final form = Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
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
                    color: scheme.primary,
                    padding: const EdgeInsets.all(48),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('app.title'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          t('app.subtitle'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onPrimary.withValues(alpha: 0.82),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          'Driven end to end by Fanny flows:\n'
                          'taps, drags, dialogs, waits and audits.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onPrimary.withValues(alpha: 0.72),
                            height: 1.5,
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
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The whole point of the demo is behind this button, so it is not a
        // ghost icon in a corner: first thing in the panel, full width, above
        // the heading of a form nobody came here to fill in.
        AppButton(
          key: const ValueKey('openAutomationsButton'),
          label: t('action.runAutomationsShort'),
          iconName: 'flows',
          expand: true,
          onPressed: widget.onOpenFlows,
        ),
        const SizedBox(height: 8),
        Text(
          t('hint.automations'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          t('action.signIn'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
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
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 18),
        AppButton(
          key: const ValueKey('signInButton'),
          label: t('action.signIn'),
          expand: true,
          loading: _busy,
          onPressed: _signIn,
        ),
        const SizedBox(height: 18),
        Text(
          '$demoEmail / $demoPassword',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
