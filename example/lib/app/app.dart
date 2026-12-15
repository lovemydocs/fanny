import 'package:flutter/material.dart';

import '../features/auth/login_page.dart';
import '../l10n/app_strings.dart';
import 'app_navigator.dart';
import 'app_shell.dart';
import 'app_state.dart';
import 'app_theme.dart';

/// Root widget. Rebuilds on locale, theme and session changes.
class FannyExampleApp extends StatelessWidget {
  const FannyExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppStrings.locale,
      builder: (context, locale, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: AppState.darkMode,
          builder: (context, isDark, _) {
            return MaterialApp(
              navigatorKey: appNavigatorKey,
              title: 'Field desk',
              debugShowCheckedModeBanner: false,
              locale: Locale(locale),
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              home: ValueListenableBuilder<bool>(
                valueListenable: AppState.signedIn,
                builder: (context, isSignedIn, _) {
                  if (!isSignedIn) {
                    return LoginPage(
                      onSignedIn: () => AppState.signedIn.value = true,
                      onOpenFlows: openFlowRunner,
                    );
                  }
                  // Keyed by locale: a const AppShell would be the identical
                  // widget after a language change and Flutter would skip
                  // rebuilding the subtree.
                  return AppShell(key: ValueKey('shell-$locale'));
                },
              ),
            );
          },
        );
      },
    );
  }
}
