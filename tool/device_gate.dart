// Runs the whole Run All catalog against a running build, through Fanny's own
// service surface, and exits non-zero if any flow fails.
//
//   dart run tool/device_gate.dart <vm-service-uri> [--report-dir=out]
//     [--only=id,id] [--timeout=180]
//
// This is the device half of the gate. `example/test/flow_gate_test.dart`
// runs the same flows under `flutter test` in ten seconds, which is what every
// pull request pays for; it buys that speed with a fake clock, so no frame
// capture completes and it has to run in Fast.
//
// The obvious next step was `integration_test` plus `flutter drive`, and it
// does not work: a widget test's frames happen when the harness pumps, not
// when the engine paints, and a drag dispatches twelve pointer moves that
// `DragTarget` only sees on a frame. `finish_job` failed there, deterministically
// and at two pump rates, while passing in the real app — the harness was
// wrong, not the product. So this drives the app as an app: `flutter run`
// starts it, the HUD runs the flows, and `ext.fanny.report` says what
// happened. Nothing is faked, including the clock, the renderer and the
// network.
import 'dart:convert';
import 'dart:io';

import 'fanny_service_client.dart';

/// A flow as the catalog describes it.
class CatalogFlow {
  CatalogFlow(Map<String, Object?> json)
    : id = '${json['id']}',
      hidden = json['hidden'] == true,
      mutates = json['mutates'] == true,
      excludeFromRunAll = json['excludeFromRunAll'] == true,
      steps = (json['steps'] as num?)?.toInt() ?? 0;

  final String id;
  final bool hidden;
  final bool mutates;
  final bool excludeFromRunAll;
  final int steps;

  /// What the HUD's **Run All** would run.
  bool get inRunAll => !hidden && !excludeFromRunAll;
}

/// What a finished run says about itself.
class RunOutcome {
  RunOutcome({required this.status, required this.failures, this.seconds = 0});

  final String status;
  final List<String> failures;
  final int seconds;

  bool get ok => status == 'completed' && failures.isEmpty;
}

Future<void> main(List<String> args) async {
  // `return 1` from main is thrown away: Dart exits 0 and a red gate reads
  // green. The exit code is the whole point of this file, so it is set here
  // and the run is a function that returns one.
  exitCode = await _gate(args);
}

Future<int> _gate(List<String> args) async {
  final positional = args.where((a) => !a.startsWith('--')).toList();
  if (positional.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/device_gate.dart <vm-service-uri> '
      '[--report-dir=path] [--only=id,id] [--timeout=180]',
    );
    return 2;
  }

  final only = (option(args, 'only') ?? '')
      .split(',')
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toSet();
  final reportDir = option(args, 'report-dir');
  final perFlow = Duration(
    seconds: int.tryParse(option(args, 'timeout') ?? '') ?? 180,
  );

  final ServiceClient client;
  try {
    client = await ServiceClient.connect(wsUri(positional.first));
  } on SocketException catch (error) {
    // Usually the app exited, or the URI is from a run that has since
    // stopped. A stack trace says none of that.
    stderr.writeln(
      'cannot reach ${positional.first}: ${error.osError?.message ?? error}\n'
      'Is `flutter run` still up? Its URI changes every run.',
    );
    return 1;
  }
  try {
    final isolateId = await client.mainIsolate();
    stdout.writeln('→ isolate $isolateId');

    if (!await _awaitApp(client, isolateId)) {
      stderr.writeln(
        'ext.fanny.* never answered with a screen. Either the host does not '
        'call registerFannyServiceExtensions(), or the app has not painted '
        'its first frame yet.',
      );
      return 1;
    }

    final catalog = await client.extension('catalog', isolateId, const {});
    if (catalog['ok'] != true) {
      stderr.writeln('catalog failed: ${catalog['error']}');
      return 1;
    }
    final flows = [
      for (final raw in (catalog['flows'] as List? ?? const []))
        CatalogFlow((raw as Map).cast<String, Object?>()),
    ];
    final runnable = [
      for (final flow in flows)
        if (flow.inRunAll)
          if (only.isEmpty || only.contains(flow.id)) flow,
    ]..sort((a, b) => a.id.compareTo(b.id));

    if (runnable.isEmpty) {
      stderr.writeln(
        'nothing to run: the build reports ${flows.length} flow(s)'
        '${only.isEmpty ? '' : ', none of them in --only'}',
      );
      return 1;
    }
    stdout.writeln(
      '→ ${runnable.length} of ${flows.length} flows are in Run All\n',
    );

    if (reportDir != null) Directory(reportDir).createSync(recursive: true);

    final broken = <String, RunOutcome>{};
    for (final flow in runnable) {
      final outcome = await _runFlow(
        client,
        isolateId,
        flow,
        budget: perFlow,
        reportDir: reportDir,
      );
      stdout.writeln(
        '${outcome.ok ? 'ok  ' : 'FAIL'} ${flow.id} '
        '(${flow.steps} steps, ${outcome.seconds}s)'
        '${outcome.ok ? '' : ' — ${outcome.status}'}',
      );
      for (final failure in outcome.failures) {
        stdout.writeln('       $failure');
      }
      if (!outcome.ok) broken[flow.id] = outcome;
    }

    stdout.writeln(
      '\n${runnable.length - broken.length}/${runnable.length} passed'
      '${broken.isEmpty ? '' : ', failed: ${broken.keys.join(', ')}'}',
    );
    return broken.isEmpty ? 0 : 1;
  } on RpcError catch (error) {
    stderr.writeln('service error: ${error.message}');
    return 1;
  } finally {
    await client.close();
  }
}

/// Waits for the app to answer with a screen behind it.
///
/// `flutter run` prints the VM Service URI before the app has painted, and
/// `run` needs an Overlay to launch into. `outline` is the honest question:
/// it answers as soon as the extensions are registered, and its `count` is
/// zero until there is a widget tree to describe.
Future<bool> _awaitApp(
  ServiceClient client,
  String isolateId, {
  Duration budget = const Duration(seconds: 60),
}) async {
  final watch = Stopwatch()..start();
  while (true) {
    try {
      final body = await client.extension('outline', isolateId, const {});
      final count = (body['count'] as num?)?.toInt() ?? 0;
      if (body['ok'] == true && count > 0) return true;
    } on RpcError {
      // Registration happens as the app boots; until then the method is
      // simply not there.
    }
    if (watch.elapsed >= budget) return false;
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
}

/// Starts [flow], waits for the HUD to finish it, and reads the report.
Future<RunOutcome> _runFlow(
  ServiceClient client,
  String isolateId,
  CatalogFlow flow, {
  required Duration budget,
  String? reportDir,
}) async {
  final watch = Stopwatch()..start();

  final started = await client.extension('run', isolateId, {
    'flowId': flow.id,
    // Run All runs these too; the confirmation exists for a person typing the
    // call by hand, not for a gate that was told to run the whole catalog.
    if (flow.mutates) 'confirm': 'true',
  });
  if (started['ok'] != true) {
    return RunOutcome(
      status: 'did not start',
      failures: ['${started['error']}'],
      seconds: watch.elapsed.inSeconds,
    );
  }

  final reached = await waitForRun(
    client,
    isolateId,
    flowId: flow.id,
    budget: budget,
  );
  if (reached == null) {
    // Closed anyway: the HUD is what the next flow needs out of the way, and
    // a wedged run is reported here, not left to poison every flow after it.
    await client.extension('close', isolateId, const {});
    return RunOutcome(
      status: 'still running after ${budget.inSeconds}s',
      failures: const [],
      seconds: watch.elapsed.inSeconds,
    );
  }

  final report = await client.extension('report', isolateId, {
    'format': 'json',
    'flowId': flow.id,
  });
  final body = report['report'];
  if (report['ok'] != true || body is! String) {
    return RunOutcome(
      status: 'no report',
      failures: ['${report['error'] ?? 'the report came back empty'}'],
      seconds: watch.elapsed.inSeconds,
    );
  }
  if (reportDir != null) {
    File('$reportDir/${flow.id}.json').writeAsStringSync(body);
  }

  // A flow that completed has returned to Fanny flow and taken its HUD with
  // it; a failed one is still up, and the launcher allows one run at a time.
  await client.extension('close', isolateId, const {});

  return _readReport(body, seconds: watch.elapsed.inSeconds);
}

/// The failed steps a JSON report names.
RunOutcome _readReport(String body, {required int seconds}) {
  final Map<String, Object?> json;
  try {
    json = jsonDecode(body) as Map<String, Object?>;
  } on FormatException catch (error) {
    return RunOutcome(
      status: 'unreadable report',
      failures: ['$error'],
      seconds: seconds,
    );
  }

  final run = switch (json['flows']) {
    List(isNotEmpty: true) && final list =>
      (list.first as Map).cast<String, Object?>(),
    _ => json,
  };
  final failures = <String>[];
  for (final raw in (run['steps'] as List? ?? const [])) {
    final step = (raw as Map).cast<String, Object?>();
    final outcome = '${step['outcome'] ?? step['status']}';
    if (outcome == 'failed' || outcome == 'blocked') {
      failures.add(
        'step ${step['index'] ?? '?'} ${step['id']} (${step['action']}): '
        '$outcome — ${step['error'] ?? 'no message'}',
      );
    }
  }
  return RunOutcome(
    status: '${run['status'] ?? 'unknown'}',
    failures: failures,
    seconds: seconds,
  );
}
