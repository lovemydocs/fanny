import 'dart:async';
import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/app_nav.dart';
import 'app/app_navigator.dart';
import 'app/app_state.dart';
import 'data/host_catalog.dart';
import 'data/job.dart';
import 'data/jobs_repository.dart';
import 'data/recording_client.dart';
import 'design/design.dart';
import 'export/run_export.dart';
import 'l10n/app_strings.dart';

void main() {
  FlutterError.onError = (details) {
    debugPrint('=== FANNY ERROR =======================================');
    debugPrint('${details.exception}');
    debugPrint('${details.stack}');
    debugPrint('=== END FANNY ERROR ===================================');
    FlutterError.presentError(details);
  };

  wireFanny();
  // Separate call on purpose: it opens `ext.fanny.*` on the VM Service so a
  // tool can drive this build. `flutter run` is what makes it reachable.
  registerFannyServiceExtensions();

  runApp(const FannyExampleApp());
  // Warm the catalog after the first frame so Watch Fanny work /
  // Break the app / Automations do not pay AssetManifest + JSON I/O
  // on the first tap.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(FlowCatalogLoader.load());
  });
}

/// Every wiring step a flow depends on, with no `runApp`, no service surface
/// and no error handler.
///
/// Those three belong to the entry point; this is the part something other
/// than `main` needs — `test/flow_gate_test.dart` runs the catalog under
/// `flutter test` and calls exactly this. Wiring that lives inside `main()`
/// is wiring a test cannot reach, which is the one change a host has to make
/// before its flows can gate a build.
void wireFanny() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowTraffic.capture = exampleCurlCapture;
  _registerAppHandlers();
  _registerHostHooks();

  // The host owns the request; Fanny only asks for the JSON, and tags what
  // comes back with whatever the host calls it.
  FannyAssets.extraCatalog = loadHostCatalog;
  FannyAssets.extraCatalogLabel = catalogUrl.isEmpty ? 'Host' : 'Remote';

  UiFlowConfig.configure(
    pace: UiFlowPace.follow,
    leaveRunnerShell: (context) async {
      final nav = appNavigatorKey.currentState;
      if (nav != null && nav.canPop()) nav.pop();
    },
    reopenFannyFlow: (context) => openFlowRunner(),
    // Run All calls this between UI flows: close any pushed route and go
    // back to the first tab so the next flow starts from a known screen.
    resetToHome: () async {
      popToRoot();
      AppState.tab.value = 0;
      await WidgetsBinding.instance.endOfFrame;
    },
    // Fanny builds the Cucumber Messages bytes and hands them over; where
    // the file goes is the host's call. Without this hook the HUD's
    // Export Cucumber button and the Fanny flow link stay hidden.
    exportRunFile: (fileName, bytes) async {
      final destination = await saveRunFile(fileName, bytes);
      debugPrint('Fanny run exported to $destination');
    },
  );
}

/// `app.*` actions the JSON catalog can call.
void _registerAppHandlers() {
  final registry = FlowHandlerRegistry.instance;

  registry.register('app.stamp', (params) async {
    final label = params['label']?.toString() ?? 'ok';
    return {
      'stamp': '$label-${DateTime.now().millisecondsSinceEpoch}',
      'label': label,
    };
  });

  registry.register('app.suggest', (params) async {
    return {'title': 'Boiler follow-up'};
  });

  registry.register('app.loadCatalog', (_) async => _loadCatalog());

  // What this action takes, so the linter checks a step that calls it and
  // ext.fanny.ping can tell a tool what to pass. Optional everywhere else
  // in this file: a register without a spec behaves exactly as before.
  registry.register(
    'app.http',
    exampleHttpCall,
    spec: const FannyActionSpec(
      description: 'One HTTP request through the host client',
      requiredParams: {'url'},
      optionalParams: {'method', 'body'},
      returns: {'statusCode', 'ok', 'body'},
    ),
  );

  registry.register('app.resetBoard', (_) async {
    popToRoot();
    // Sign out first so Login is the root for the next UI steps.
    AppState.reset();
    jobsRepository.resetSyncAttempts();
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'count': defaultJobs.length};
  });

  /// Counters the dashboard shows, so a flow can compare UI with state.
  registry.register('app.metrics', (_) async {
    return {
      'status': 'ok',
      'open': AppState.openCount,
      'done': AppState.doneCount,
      'overdue': AppState.overdueCount,
      'starred': AppState.starred.value.length,
      'inbox': AppState.inbox.value.length,
    };
  });

  /// Fails twice before it succeeds while `Flaky sync` is on: a step with
  /// `retry: 2` ends up green and reported as flaky.
  registry.register('app.flakySync', (_) async {
    final result = await jobsRepository.sync();
    return {...result, 'action': 'flakySync'};
  });

  /// Flips an automation-lab switch. Flows use it in `alwaysRun` cleanup.
  registry.register('app.setLab', (params) async {
    final flag = params['flag']?.toString();
    final value = params['value'] == true || params['value'] == 'true';
    final notifier = switch (flag) {
      'brokenLayout' => AppState.labBrokenLayout,
      'flakySync' => AppState.labFlakySync,
      'offline' => AppState.labOffline,
      'hostCatalog' => AppState.labHostCatalog,
      _ => null,
    };
    if (notifier == null) {
      throw ArgumentError('Unknown lab flag "$flag"');
    }
    notifier.value = value;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'flag': flag, 'value': value};
  });

  /// Refills the Inbox so `inbox_triage` always has something to archive.
  registry.register('app.seedInbox', (params) async {
    final count = (params['count'] as num?)?.toInt() ?? defaultInbox.length;
    final seeded = defaultInbox.take(count.clamp(1, defaultInbox.length));
    AppState.inbox.value = List<InboxMessage>.of(seeded);
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'count': AppState.inbox.value.length};
  });

  /// Restores the locale after an i18n flow (used with `alwaysRun`).
  registry.register('app.setLocale', (params) async {
    final code = params['code']?.toString() ?? 'en';
    if (!AppStrings.supported.contains(code)) {
      throw ArgumentError('Unsupported locale "$code"');
    }
    AppStrings.locale.value = code;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'locale': code};
  });

  /// Sets app brightness without tapping, for setup and cleanup steps.
  registry.register('app.setTheme', (params) async {
    final dark = params['dark'] == true || params['dark'] == 'true';
    AppState.darkMode.value = dark;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'dark': dark};
  });

  /// Jumps to a shell tab without tapping, for setup steps.
  registry.register('app.goTo', (params) async {
    final tab = params['tab']?.toString() ?? 'dashboard';
    final index = switch (tab) {
      'dashboard' => 0,
      'board' => 1,
      'schedule' => 2,
      'inbox' => 3,
      'settings' => 4,
      _ => throw ArgumentError('Unknown tab "$tab"'),
    };
    popToRoot();
    AppState.tab.value = index;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'tab': tab, 'index': index};
  });
}

/// Everything a host app teaches Fanny about its own design system.
void _registerHostHooks() {
  // Types usable as `{"type": "AppCard"}` and as dialog / button types.
  UiDriver.registerWidgetType('AppButton', (widget) => widget is AppButton);
  UiDriver.registerWidgetType(
    'AppPrimaryButton',
    (widget) =>
        widget is AppButton && widget.variant == AppButtonVariant.primary,
  );
  UiDriver.registerWidgetType(
    'AppSecondaryButton',
    (widget) =>
        widget is AppButton && widget.variant == AppButtonVariant.secondary,
  );
  UiDriver.registerWidgetType('AppDialog', (widget) => widget is AppDialog);
  UiDriver.registerWidgetType('AppCard', (widget) => widget is AppCard);
  UiDriver.registerWidgetType('AppChip', (widget) => widget is AppChip);
  UiDriver.registerWidgetType('AppField', (widget) => widget is AppField);
  UiDriver.registerWidgetType(
    'AppNavButton',
    (widget) => widget is AppNavButton,
  );
  UiDriver.dialogTypeNames.add('AppDialog');

  // Tap the component's own callback instead of a synthetic pointer.
  UiDriver.buttonTapResolver = _appButtonTap;

  // `{"enabled": true}` waits until the component says it is actionable.
  UiDriver.enabledTest = _appButtonEnabled;

  // Steps settle only once the app's spinner is gone.
  UiDriver.loaderTest = (widget) => widget is AppLoader;

  // `{"icon": "starFilled"}` resolves through the app's icon set.
  UiDriver.iconResolver = AppIcons.byName;

  UiDriver.dropdownButtonTest = (widget) => widget is DropdownButton;

  // `{"l10n": "action.markDone"}` resolves in the active locale.
  UiTextResolver.lookup = AppStrings.lookup;
  // Finder inspector can offer l10n candidates for on-screen text.
  UiTextResolver.keyForText = AppStrings.keyForText;
}

/// Walks up from the matched element to the design-system button.
VoidCallback? _appButtonTap(Element element) {
  var current = element;
  for (var depth = 0; depth < 6; depth++) {
    final widget = current.widget;
    if (widget is AppButton) return widget.tapAction;
    if (widget is AppIconButton) return widget.tapAction;
    if (widget is AppNavButton) return widget.tapAction;
    Element? parent;
    current.visitAncestorElements((ancestor) {
      parent = ancestor;
      return false;
    });
    final next = parent;
    if (next == null) return null;
    current = next;
  }
  return null;
}

bool _appButtonEnabled(Element element) {
  final widget = element.widget;
  if (widget is AppButton) return widget.isEnabled;
  if (widget is AppIconButton) return widget.isEnabled;
  if (widget is AppNavButton) return true;
  // Anything the design system does not own counts as actionable.
  return true;
}

Future<Map<String, dynamic>> _loadCatalog() async {
  try {
    final response = await exampleHttp
        .get(Uri.parse('https://dummyjson.com/products?limit=8'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final products = body['products'] as List<dynamic>? ?? const [];
    final jobs = <Job>[];
    for (var i = 0; i < products.length; i++) {
      final product = products[i] as Map<String, dynamic>;
      final title = product['title']?.toString() ?? 'Job ${i + 1}';
      final brand = product['brand']?.toString();
      final category = product['category']?.toString() ?? 'catalog';
      jobs.add(
        Job(
          id: 'item${i + 1}',
          title: title,
          subtitle: brand == null || brand.isEmpty ? category : brand,
        ),
      );
    }
    if (jobs.isEmpty) {
      throw StateError('Empty catalog');
    }
    AppState.catalog.value = List<Job>.of(jobs);
    return _catalogResult(jobs, source: 'network');
  } catch (_) {
    final fallback = List<Job>.of(defaultJobs);
    AppState.catalog.value = fallback;
    return _catalogResult(fallback, source: 'fallback');
  }
}

Map<String, dynamic> _catalogResult(List<Job> jobs, {required String source}) {
  return {
    'count': jobs.length,
    'firstTitle': jobs.first.title,
    'source': source,
    'tracks': [
      for (final job in jobs)
        {'id': job.id, 'title': job.title, 'subtitle': job.subtitle},
    ],
  };
}
