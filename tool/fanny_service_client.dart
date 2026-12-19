// The thinnest VM Service client that can drive `ext.fanny.*`, shared by
// `service_smoke.dart` and `device_gate.dart`.
//
// Dependency-free on purpose: this package depends on nothing but the Flutter
// SDK, and a tool that checks it should not be the exception.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// `http://127.0.0.1:PORT/TOKEN=/` → `ws://127.0.0.1:PORT/TOKEN=/ws`.
Uri wsUri(String raw) {
  var uri = Uri.parse(raw.trim());
  if (uri.scheme == 'http') uri = uri.replace(scheme: 'ws');
  if (uri.scheme == 'https') uri = uri.replace(scheme: 'wss');
  if (!uri.path.endsWith('/ws')) {
    final path = uri.path.endsWith('/') ? '${uri.path}ws' : '${uri.path}/ws';
    uri = uri.replace(path: path);
  }
  return uri;
}

String? option(List<String> args, String name) {
  for (final arg in args) {
    if (arg.startsWith('--$name=')) return arg.substring(name.length + 3);
  }
  return null;
}

/// One line per interesting field, with long payloads cut to their size.
String summary(Map<String, Object?> body) {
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
class RpcError implements Exception {
  RpcError(this.code, this.message);

  final int code;
  final String message;
}

/// The thinnest VM Service client that can call an extension.
class ServiceClient {
  ServiceClient(this._socket) {
    _socket.listen(
      _onMessage,
      onDone: _onDone,
      onError: (Object error) {
        _failAll(RpcError(-1, '$error'));
      },
    );
  }

  static Future<ServiceClient> connect(Uri uri) async =>
      ServiceClient(await WebSocket.connect(uri.toString()));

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
        RpcError(error['code'] as int? ?? -1, '${error['message']}'),
      );
      return;
    }
    completer.complete(message['result'] as Map<String, Object?>? ?? {});
  }

  void _onDone() => _failAll(RpcError(-1, 'The VM Service closed.'));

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
        throw RpcError(-2, '$method timed out after 30s.');
      },
    );
  }

  /// The isolate Fanny runs in: the main one, or the only one there is.
  Future<String> mainIsolate() async {
    final vm = await rpc('getVM', const {});
    final isolates = (vm['isolates'] as List?) ?? const [];
    if (isolates.isEmpty) throw RpcError(-1, 'The VM reports no isolates.');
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

/// Polls `ext.fanny.report` until the run of [flowId] is over, and returns the
/// status it ended on — or null if [budget] ran out first.
///
/// `ping.isRunning` is the wrong signal and reads like the right one: it is
/// `UiFlowLauncher.isActive`, "the HUD is up", which a *failed* run keeps true
/// on purpose so the tester can read the failure and rerun. Polling it waits
/// out the whole budget on exactly the run a gate exists to catch. The
/// report's own `status` is the run: `running` until the flow reaches
/// `completed` or `error`.
Future<String?> waitForRun(
  ServiceClient client,
  String isolateId, {
  required String flowId,
  required Duration budget,
  Duration every = const Duration(milliseconds: 400),
}) async {
  final watch = Stopwatch()..start();
  while (watch.elapsed < budget) {
    await Future<void>.delayed(every);
    final body = await client.extension('report', isolateId, {
      'format': 'json',
      'flowId': flowId,
    });
    final report = body['report'];
    // Not readable yet: the run starts before its first step completes, and
    // until then there is nothing to report on.
    if (body['ok'] != true || report is! String) continue;
    final status = '${(jsonDecode(report) as Map)['status']}';
    if (status == 'completed' || status == 'error') return status;
  }
  return null;
}
