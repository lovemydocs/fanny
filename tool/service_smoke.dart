// Drives `ext.fanny.*` against a running app, over the Dart VM Service.
//
// It is the one check the test suite cannot do: `FannyService.handle` is unit
// tested, but the path from a tool outside the process — JSON-RPC, isolate
// lookup, `registerExtension`, `jsonEncode` of the body — only exists in a
// real run. Two methods in particular never run anywhere else, because both
// need a live widget tree: `run`, which walks the tree for an Overlay, and
// `recording`, which does the same and then leaves the HUD up.
//
// No package dependency on purpose. The VM Service protocol is JSON-RPC over
// a WebSocket, and `dart:io` already speaks that, so this stays a file you can
// copy into any host app without touching its pubspec.
//
//   dart run tool/service_smoke.dart <vm-service-uri> [--flow=smoke]
//     [--report-out=run.json]
//
// Get the URI from `flutter run`'s "A Dart VM Service on … is available at:"
// line. Both the http and the ws spelling work.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'fanny_service_client.dart';

Future<void> main(List<String> args) async {
  // A `return` from main does not set the exit code; this does.
  exitCode = await _smoke(args);
}

Future<int> _smoke(List<String> args) async {
  final positional = args.where((a) => !a.startsWith('--')).toList();
  if (positional.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/service_smoke.dart <vm-service-uri> '
      '[--flow=id] [--report-out=path]',
    );
    return 2;
  }
  final flowId = option(args, 'flow') ?? 'smoke';
  final uri = wsUri(positional.first);

  stdout.writeln('→ $uri');
  final client = await ServiceClient.connect(uri);
  try {
    final isolateId = await client.mainIsolate();
    stdout.writeln('→ isolate $isolateId\n');

    var failures = 0;
    Future<Map<String, Object?>?> call(
      String method, [
      Map<String, String> params = const {},
    ]) async {
      final label = [
        method,
        for (final entry in params.entries) '${entry.key}=${entry.value}',
      ].join(' ');
      stdout.writeln('── $label');
      try {
        final body = await client.extension(method, isolateId, params);
        if (body['ok'] != true) failures++;
        stdout.writeln(summary(body));
        stdout.writeln('');
        return body;
      } on RpcError catch (error) {
        failures++;
        stdout.writeln('   RPC ${error.code}: ${error.message}\n');
        return null;
      }
    }

    await call('ping');
    await call('catalog');
    final outline = await call('outline');

    // One action against the live tree, with no flow and no HUD. The key
    // comes from the outline that just came back rather than from a guess:
    // what is on screen depends on where the app happens to be, and a finder
    // that misses would say nothing about whether `step` works. `ui.readText`
    // reads, so the screen is the same afterwards.
    final key = _readableKey(outline);
    if (key == null) {
      stdout.writeln('── step skipped: the outline shows no keyed widget\n');
    } else {
      await call('step', {
        'action': 'ui.readText',
        // The finder goes inside "params", not next to "action".
        'params': jsonEncode({'key': key}),
      });
    }

    final started = await call('run', {'flowId': flowId});
    if (started?['ok'] == true) {
      final reached = await waitForRun(
        client,
        isolateId,
        flowId: flowId,
        budget: const Duration(seconds: 30),
      );
      stdout.writeln(
        reached == null ? '   run still going\n' : '   run $reached\n',
      );
      if (reached != 'completed') failures++;
      final json = await call('report', {'format': 'json', 'flowId': flowId});
      await call('report', {'format': 'junit', 'flowId': flowId});

      // The report is the only answer worth keeping: it says which step
      // failed, and the console elides it at 220 characters.
      final out = option(args, 'report-out');
      if (out != null && json?['report'] is String) {
        File(out).writeAsStringSync(json!['report'] as String);
        stdout.writeln('   written to $out\n');
      }
    }

    // A failed flow leaves its HUD up on purpose, and the recorder refuses
    // to start while a run is open.
    await call('close');

    await call('recording', {'action': 'start'});
    await call('recording', {'action': 'status'});
    await call('recording', {'action': 'stop'});

    stdout.writeln(
      failures == 0 ? 'All calls ok.' : '$failures call(s) failed.',
    );
    return failures == 0 ? 0 : 1;
  } finally {
    await client.close();
  }
}

/// A key from the outline that `ui.readText` can read.
///
/// Framework keys are in there too and are perfectly targetable — Scaffold
/// labels its slots `ValueKey(_ScaffoldSlot.body)`, and Fanny matches on the
/// value's string — but reading text off one says nothing. A leading
/// underscore is the convention for a private name, so skip those, and
/// prefer a row that already shows the text the read should come back with.
String? _readableKey(Map<String, Object?>? outline) {
  final lines = [
    for (final line in (outline?['lines'] as List?) ?? const []) '$line',
  ];
  String? keyIn(String line) {
    final match = RegExp(r'key=(\S+)').firstMatch(line);
    final name = match?.group(1);
    if (name == null || name.startsWith('_')) return null;
    return name;
  }

  for (final line in lines) {
    if (!line.contains('text="') || line.contains('text=""')) continue;
    final name = keyIn(line);
    if (name != null) return name;
  }
  for (final line in lines) {
    final name = keyIn(line);
    if (name != null) return name;
  }
  return null;
}
