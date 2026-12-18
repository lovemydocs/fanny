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
//
// Get the URI from `flutter run`'s "A Dart VM Service on … is available at:"
// line. Both the http and the ws spelling work.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<int> main(List<String> args) async {
  final positional = args.where((a) => !a.startsWith('--')).toList();
  if (positional.isEmpty) {
    stderr.writeln(
      'usage: dart run tool/service_smoke.dart <vm-service-uri> [--flow=id]',
    );
    return 2;
  }
  final flowId = _option(args, 'flow') ?? 'smoke';
  final uri = _wsUri(positional.first);

  stdout.writeln('→ $uri');
  final client = await _ServiceClient.connect(uri);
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
        stdout.writeln(_summary(body));
        stdout.writeln('');
        return body;
      } on _RpcError catch (error) {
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
      final finished = await _waitForIdle(client, isolateId);
      stdout.writeln(finished ? '   run finished\n' : '   run still going\n');
      if (!finished) failures++;
      await call('report', {'format': 'json', 'flowId': flowId});
      await call('report', {'format': 'junit', 'flowId': flowId});
    }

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

/// Polls `ping` until the run is over, up to [tries] times.
Future<bool> _waitForIdle(
  _ServiceClient client,
  String isolateId, {
  int tries = 60,
}) async {
  for (var i = 0; i < tries; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final body = await client.extension('ping', isolateId, const {});
    if (body['isRunning'] != true) return true;
  }
  return false;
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

String? _option(List<String> args, String name) {
  for (final arg in args) {
    if (arg.startsWith('--$name=')) return arg.substring(name.length + 3);
  }
  return null;
}

/// `http://127.0.0.1:PORT/TOKEN=/` → `ws://127.0.0.1:PORT/TOKEN=/ws`.
Uri _wsUri(String raw) {
  var uri = Uri.parse(raw.trim());
  if (uri.scheme == 'http') uri = uri.replace(scheme: 'ws');
  if (uri.scheme == 'https') uri = uri.replace(scheme: 'wss');
  if (!uri.path.endsWith('/ws')) {
    final path = uri.path.endsWith('/') ? '${uri.path}ws' : '${uri.path}/ws';
    uri = uri.replace(path: path);
  }
  return uri;
}

/// One line per interesting field, with long payloads cut to their size.
String _summary(Map<String, Object?> body) {
  final lines = <String>[];
  for (final entry in body.entries) {
    final value = entry.value;
    final text = switch (value) {
      String() when value.length > 220 => '<${value.length} chars>',
      List() when value.length > 6 => '<${value.length} items>',
      Map() => '<${value.length} keys>',
      _ => jsonEncode(value),
    };
    lines.add('   ${entry.key}: $text');
  }
  return lines.join('\n');
}

/// A JSON-RPC error the VM Service returned, as opposed to one Fanny answered.
class _RpcError implements Exception {
  _RpcError(this.code, this.message);

  final int code;
  final String message;
}

/// The thinnest VM Service client that can call an extension.
class _ServiceClient {
  _ServiceClient(this._socket) {
    _socket.listen(
      _onMessage,
      onDone: _onDone,
      onError: (Object error) {
        _failAll(_RpcError(-1, '$error'));
      },
    );
  }

  static Future<_ServiceClient> connect(Uri uri) async =>
      _ServiceClient(await WebSocket.connect(uri.toString()));

  final WebSocket _socket;
  final _pending = <int, Completer<Map<String, Object?>>>{};
  var _nextId = 1;

  void _onMessage(Object? raw) {
    final message = jsonDecode(raw! as String) as Map<String, Object?>;
    final id = message['id'];
    if (id == null) return; // A stream event; this client subscribes to none.
    final completer = _pending.remove(int.parse('$id'));
    if (completer == null) return;
    final error = message['error'] as Map<String, Object?>?;
    if (error != null) {
      completer.completeError(
        _RpcError(error['code'] as int? ?? -1, '${error['message']}'),
      );
      return;
    }
    completer.complete(message['result'] as Map<String, Object?>? ?? {});
  }

  void _onDone() => _failAll(_RpcError(-1, 'The VM Service closed.'));

  void _failAll(Object error) {
    for (final completer in _pending.values.toList()) {
      if (!completer.isCompleted) completer.completeError(error);
    }
    _pending.clear();
  }

  Future<Map<String, Object?>> rpc(String method, Map<String, Object?> params) {
    final id = _nextId++;
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;
    _socket.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _pending.remove(id);
        throw _RpcError(-2, '$method timed out after 30s.');
      },
    );
  }

  /// The isolate Fanny runs in: the main one, or the only one there is.
  Future<String> mainIsolate() async {
    final vm = await rpc('getVM', const {});
    final isolates = (vm['isolates'] as List?) ?? const [];
    if (isolates.isEmpty) throw _RpcError(-1, 'The VM reports no isolates.');
    final main = isolates.cast<Map<String, Object?>>().firstWhere(
      (isolate) => isolate['name'] == 'main',
      orElse: () => isolates.first as Map<String, Object?>,
    );
    return '${main['id']}';
  }

  /// Calls `ext.fanny.<name>`. Every value goes as a string, which is what
  /// `registerExtension` hands the handler.
  Future<Map<String, Object?>> extension(
    String name,
    String isolateId,
    Map<String, String> params,
  ) => rpc('ext.fanny.$name', {'isolateId': isolateId, ...params});

  Future<void> close() => _socket.close();
}
