// Writes the widget test that makes your flows fail the build.
//
//   dart run fanny:fanny_gate                    # what it will write, and why
//   dart run fanny:fanny_gate --install          # writes test/flow_gate_test.dart
//     [--out path] [--app 'const MyApp()'] [--wiring 'wireFanny()']
//     [--import package:my_app/main.dart] [--force] [--stdout]
//
// The gate needs no Fanny API a host does not already have: `FlowRunnerCubit`
// is the whole run loop and imports no Material, no `BuildContext` and no
// Overlay, so a widget test can run exactly what the HUD's **Run All** runs.
// What it does need is five things a widget test gets wrong by default — a
// fake clock in front of frame capture, asset I/O that never completes inside
// `testWidgets`, deadlines measured on the real clock — and every host was
// deriving those from the documentation, or finding them the slow way.
//
// So this writes them, once, into a file the host then owns. No new
// dependency: `flutter_test` is already in a Flutter project's
// `dev_dependencies`, and nothing here is imported by the app.
import 'dart:io';

const _defaultOut = 'test/flow_gate_test.dart';

/// `--flag value` or `--flag=value`, last one wins.
String? _option(List<String> args, String name) {
  String? found;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--$name' && i + 1 < args.length) found = args[i + 1];
    if (args[i].startsWith('--$name=')) {
      found = args[i].substring(name.length + 3);
    }
  }
  return found;
}

/// Every `--import` given, in order.
List<String> _imports(List<String> args) {
  final out = <String>[];
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--import' && i + 1 < args.length) out.add(args[i + 1]);
    if (args[i].startsWith('--import=')) {
      out.add(args[i].substring('--import='.length));
    }
  }
  return out;
}

String _gate({
  required List<String> imports,
  required String app,
  required String wiring,
}) {
  final hostImports = imports.isEmpty
      ? "// TODO(fanny): import your app and whatever wires Fanny, e.g.\n"
            "// import 'package:my_app/main.dart';"
      : [for (final uri in imports) "import '$uri';"].join('\n');

  return '''
@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
$hostImports

/// Runs the flows the HUD's **Run All** runs, and fails the build on a failed
/// step. Written by `dart run fanny:fanny_gate --install`; yours to edit.
///
/// Five things a widget test needs, all of them below:
///
/// 1. **Wiring a test can reach.** Handlers, host hooks and config usually
///    live inside `main()`, where a test cannot call them. Pull them into a
///    function — `$wiring` here — and call it from `setUpAll`.
/// 2. **Fast pace, not Follow.** Follow captures a filmstrip PNG before every
///    tap, and capturing a frame is real async that a fake clock never
///    finishes: the tap simply never returns.
/// 3. **No screenshot on failure**, for the same reason. Without this the one
///    step a gate exists to catch hangs instead of naming itself.
/// 4. **Load the catalog outside `testWidgets`.** Reading the asset bundle is
///    real I/O and the clock inside a test body is fake, so that Future never
///    completes. `setUpAll` runs outside it.
/// 5. **Pump while the flow runs, against the real clock.** Steps wait on
///    frames, and a widget test only produces one when the tester says so;
///    deadlines are measured on `DateTime.now()`, so counting pumped ticks
///    gives a flow a fraction of its budget and looks exactly like a wedge.
///
/// https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md has the long
/// version, including what this does not cover.

/// Flows **Run All** would run, in the same order.
///
/// `FANNY_GATE_ONLY=smoke,sign_in` narrows it to a comma-separated list of
/// ids, which is how you debug one flow without paying for all of them.
List<FlowDefinition> _runnable(List<FlowDefinition> flows) {
  final only = (Platform.environment['FANNY_GATE_ONLY'] ?? '')
      .split(',')
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toSet();
  return [
    for (final flow in flows)
      if (!flow.hidden && !flow.excludeFromRunAll)
        if (only.isEmpty || only.contains(flow.id)) flow,
  ]..sort((a, b) => a.id.compareTo(b.id));
}

/// Drives [cubit] to a terminal state, pumping frames the whole way.
///
/// The run is deliberately not awaited on its own: that deadlocks, because
/// the thing it is waiting for is the frames this loop produces.
Future<FlowRunnerState?> _runToEnd(
  WidgetTester tester,
  FlowRunnerCubit cubit,
  FlowDefinition flow, {
  Duration budget = const Duration(seconds: 90),
}) async {
  Object? crash;
  // Labels come from the expanded flow: the runner inlines every
  // `ui.runFlow` before it starts, so indexing the file on disk mislabels
  // every step after the first fragment.
  final expanded = FlowStepExpander.tryExpand(flow);
  final trail = <String>[];
  void record() {
    final state = cubit.state;
    trail.add(switch (state) {
      FlowRunnerStateRunning(:final currentStepIndex) =>
        'run  \${currentStepIndex + 1}/\${expanded.steps.length} '
            '\${expanded.steps[currentStepIndex].action} '
            '\${expanded.steps[currentStepIndex].params}',
      FlowRunnerStateStepCompleted(:final completedStepIndex) =>
        'done \${completedStepIndex + 1}',
      FlowRunnerStateError(:final failedStepIndex, :final errorMessage) =>
        'FAIL \${failedStepIndex + 1}: \$errorMessage',
      FlowRunnerStateFlowCompleted() => 'completed',
      _ => state.runtimeType.toString(),
    });
  }

  cubit.addListener(record);
  final run = cubit.runFlow(flow).catchError((Object e) => crash = e);

  final clock = Stopwatch()..start();
  const tick = Duration(milliseconds: 50);
  var terminal = false;
  while (clock.elapsed < budget) {
    await tester.pump(tick);
    final state = cubit.state;
    if (state is FlowRunnerStateFlowCompleted ||
        state is FlowRunnerStateError) {
      terminal = true;
      break;
    }
  }
  cubit.removeListener(record);

  if (trail.isNotEmpty) debugPrint('  \${trail.join('\\n  ')}');
  if (!terminal) {
    // Not awaited: the run is wedged, and awaiting it here is how a gate
    // turns into a silent timeout instead of a report.
    debugPrint('  (no terminal state after \${budget.inSeconds}s)');
    final outline = UiDriver.screenOutlineLines();
    debugPrint('  screen: \${outline.length} rows');
    for (final line in outline.take(12)) {
      debugPrint('    \$line');
    }
    return null;
  }
  await run;
  if (crash != null) fail('\${flow.id} threw outside the runner: \$crash');
  return cubit.state;
}

/// The failed steps in a terminal state, as lines a reader can act on.
List<String> _failures(FlowRunnerState? state) => switch (state) {
  null => ['did not reach a terminal state inside the budget'],
  FlowRunnerStateError(
    :final flow,
    :final failedStepIndex,
    :final errorMessage,
  ) =>
    [
      '\${flow.id} step \${failedStepIndex + 1} '
          '(\${flow.steps[failedStepIndex].action}): \$errorMessage',
    ],
  FlowRunnerStateFlowCompleted(:final flow, :final completedSteps) => [
    for (var i = 0; i < completedSteps.length; i++)
      if (completedSteps[i].outcome == StepOutcome.failed ||
          completedSteps[i].outcome == StepOutcome.blocked)
        '\${flow.id} step \${i + 1} (\${completedSteps[i].outcome.name}): '
            '\${completedSteps[i].errorMessage ?? 'no message'}',
  ],
  _ => ['did not reach a terminal state: \${state.runtimeType}'],
};

void main() {
  late List<FlowDefinition> flows;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    $wiring
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.captureFailureScreenshots = false;
    // TODO(fanny): stub anything that leaves the process. `flutter test`
    // answers every real HTTP request with 400 by design, so a flow that
    // calls your API fails for a reason that says nothing about the app.
    // Swap the client your handlers use for a fake one here.
    flows = (await FlowCatalogLoader.load()).flows;
  });

  test('the catalog loads from the asset bundle', () {
    expect(
      flows,
      isNotEmpty,
      reason:
          'no catalog reached the test bundle — check that the folder is '
          'listed under flutter: assets: and holds at least one .json',
    );
    expect(_runnable(flows), isNotEmpty);
    debugPrint(
      'catalog: \${flows.length} flows, \${_runnable(flows).length} runnable',
    );
  });

  testWidgets('every Run All flow passes', (tester) async {
    final broken = <String>[];
    for (final flow in _runnable(flows)) {
      await tester.pumpWidget($app);
      await tester.pump(const Duration(milliseconds: 100));

      final watch = Stopwatch()..start();
      final cubit = FlowRunnerCubit();
      final state = await _runToEnd(tester, cubit, flow);
      final failures = _failures(state);
      debugPrint(
        '\${failures.isEmpty ? 'ok  ' : 'FAIL'} \${flow.id} '
        '(\${flow.steps.length} steps, \${watch.elapsed.inSeconds}s)',
      );
      broken.addAll(failures);
      await cubit.close();
    }

    expect(broken, isEmpty, reason: broken.join('\\n'));
  }, timeout: const Timeout(Duration(minutes: 6)));
}
''';
}

int _run(List<String> args) {
  if (args.contains('-h') || args.contains('--help')) {
    stdout.writeln(_usage);
    return 0;
  }

  final imports = _imports(args);
  final app = _option(args, 'app') ?? 'const MyApp()';
  var wiring = _option(args, 'wiring') ?? 'wireFanny()';
  if (!wiring.endsWith(';')) wiring = '$wiring;';
  final body = _gate(imports: imports, app: app, wiring: wiring);

  if (args.contains('--stdout')) {
    stdout.write(body);
    return 0;
  }
  if (!args.contains('--install')) {
    stdout.writeln(_usage);
    return 0;
  }

  final out = File(_option(args, 'out') ?? _defaultOut);
  if (out.existsSync() && !args.contains('--force')) {
    stderr.writeln(
      '${out.path} already exists. Pass --force to replace it, or --out to '
      'write somewhere else.',
    );
    return 1;
  }
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(body);

  final placeholders = <String>[
    if (imports.isEmpty) 'the import of your app',
    if (_option(args, 'app') == null) 'the root widget ($app)',
    if (_option(args, 'wiring') == null) 'the call that wires Fanny ($wiring)',
  ];

  stdout.writeln('wrote ${out.path}');
  if (placeholders.isNotEmpty) {
    stdout.writeln(
      '\nIt will not compile until you fill in:\n'
      '${placeholders.map((p) => '  - $p').join('\n')}\n'
      'Each one is marked in the file. Or pass --import, --app and --wiring '
      'and run this again with --force.',
    );
  }
  stdout.writeln(
    '\nThen:\n'
    '  flutter test ${out.path}\n'
    '  FANNY_GATE_ONLY=<id> flutter test ${out.path}   # one flow\n\n'
    'In CI it is a test like any other. What it does not cover — a real '
    'device, platform channels, a layout audit outside debug — is in\n'
    '  https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md',
  );
  return 0;
}

const _usage =
    '''
Writes the widget test that makes your Fanny flows fail the build.

  dart run fanny:fanny_gate --install

Options:
  --install              write the file (without it, this text)
  --out <path>           default: $_defaultOut
  --import <uri>         your app's import; repeatable
  --app <expression>     the root widget to pump, e.g. "const MyApp()"
  --wiring <call>        the call that registers handlers, hooks and config,
                         e.g. "wireFanny()"
  --force                replace a file that is already there
  --stdout               print it instead of writing it

Filled in, it needs no editing:

  dart run fanny:fanny_gate --install \\
    --import package:my_app/main.dart --app "const MyApp()" \\
    --wiring "wireFanny()"

The flows it runs are the ones **Run All** runs: every flow that is not
hidden and not excludeFromRunAll. A failed step fails the test and names
itself.''';

void main(List<String> args) {
  exitCode = _run(args);
}
