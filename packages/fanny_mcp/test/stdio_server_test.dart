import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test(
    'negotiates MCP stdio, gates mutation tools and reports bridge mode',
    () async {
      final vm = await _FakeVmService.start();
      addTearDown(vm.close);

      final readOnly = await _McpProcess.start(vm.uri);
      addTearDown(readOnly.close);
      final readOnlyTools = await readOnly.listTools();
      final readOnlyNames = _toolNames(readOnlyTools);
      expect(readOnlyNames, containsAll(['fanny_ping', 'fanny_outline']));
      for (final name in [
        'fanny_step',
        'fanny_run',
        'fanny_run_all',
        'fanny_close',
      ]) {
        expect(readOnlyNames, isNot(contains(name)));
      }
      final readOnlyPing = await readOnly.callTool('fanny_ping');
      final readOnlyBody = _contentJson(readOnlyPing);
      expect((readOnlyBody['bridge'] as Map)['mutationsAllowed'], isFalse);
      expect((readOnlyBody['bridge'] as Map)['uriSource'], 'flag');
      expect(jsonEncode(readOnlyBody), isNot(contains('local-token')));

      final interactive = await _McpProcess.start(vm.uri, allowMutations: true);
      addTearDown(interactive.close);
      final interactiveNames = _toolNames(await interactive.listTools());
      expect(
        interactiveNames,
        containsAll([
          'fanny_step',
          'fanny_run',
          'fanny_run_all',
          'fanny_close',
        ]),
      );
      expect(interactiveNames, containsAll(_allTools));
      final interactiveBody = _contentJson(
        await interactive.callTool('fanny_ping'),
      );
      expect((interactiveBody['bridge'] as Map)['mutationsAllowed'], isTrue);

      const finderError = 'Finder matched 0 nodes; nearMiss: key=submit';
      final failedStep = await interactive.callTool('fanny_step', {
        'action': 'ui.miss',
        'params': {'key': 'submit'},
      });
      expect(failedStep['result'], containsPair('isError', true));
      final failedText = _contentText(failedStep);
      final failedHeader =
          jsonDecode(failedText.split('\n').first) as Map<String, Object?>;
      expect(failedHeader['error'], finderError);
      expect(failedText, contains('type=ElevatedButton text="Submit" key=submit'));
      expect(vm.calls['ext.fanny.outline'], isNull);

      vm.outlineSequence.addAll([
        ['key=home type=Scaffold'],
        ['key=details type=Scaffold'],
        ['key=details type=Scaffold'],
      ]);
      final successfulStep = await interactive.callTool('fanny_step', {
        'action': 'ui.tap',
        'params': <String, Object?>{},
      });
      final successText = _contentText(successfulStep);
      final successHeader =
          jsonDecode(successText.split('\n').first) as Map<String, Object?>;
      expect((successHeader['snapshot'] as Map)['status'], 'stable');
      expect(vm.calls['ext.fanny.outline'], 3);

      final priorOutlineCalls = vm.calls['ext.fanny.outline'];
      await interactive.callTool('fanny_step', {
        'action': 'ui.readText',
        'params': <String, Object?>{},
        'snapshot': false,
      });
      expect(vm.calls['ext.fanny.outline'], priorOutlineCalls);
      final recordingCalls = vm.calls['ext.fanny.recording'];
      final denied = await readOnly.callTool('fanny_recording', {
        'action': 'start',
      });
      expect(denied['result'], containsPair('isError', true));
      expect(vm.calls['ext.fanny.recording'], recordingCalls);
    },
  );
}

const _allTools = [
  'fanny_ping',
  'fanny_outline',
  'fanny_catalog',
  'fanny_step',
  'fanny_run',
  'fanny_run_all',
  'fanny_report',
  'fanny_close',
  'fanny_shot',
  'fanny_recording',
];

List<String> _toolNames(Map<String, Object?> response) {
  final result = response['result'] as Map<String, Object?>;
  final tools = result['tools'] as List<Object?>;
  return tools
      .cast<Map<String, Object?>>()
      .map((tool) => tool['name'] as String)
      .toList();
}

Map<String, Object?> _contentJson(Map<String, Object?> response) {
  final result = response['result'] as Map<String, Object?>;
  final content = result['content'] as List<Object?>;
  final text = content.cast<Map<String, Object?>>().first['text'] as String;
  return jsonDecode(text) as Map<String, Object?>;
}

String _contentText(Map<String, Object?> response) {
  final result = response['result'] as Map<String, Object?>;
  final content = result['content'] as List<Object?>;
  return content.cast<Map<String, Object?>>().first['text'] as String;
}

class _McpProcess {
  _McpProcess(this._process) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_onLine);
    _process.stderr.drain<void>();
  }

  final Process _process;
  final Map<int, Completer<Map<String, Object?>>> _pending = {};
  int _nextId = 1;

  static Future<_McpProcess> start(
    String vmUri, {
    bool allowMutations = false,
  }) async {
    final args = [
      'run',
      'bin/fanny_mcp.dart',
      '--vm-service-uri',
      vmUri,
      if (allowMutations) '--allow-mutations',
    ];
    final process = await Process.start(
      Platform.resolvedExecutable,
      args,
      workingDirectory: Directory.current.path,
    );
    return _McpProcess(process);
  }

  Future<Map<String, Object?>> listTools() async {
    final initializeId = _nextId++;
    final initialize = _send(initializeId, 'initialize', {
      'protocolVersion': '2025-11-25',
      'capabilities': <String, Object?>{},
      'clientInfo': {'name': 'fanny_mcp_test', 'version': '1'},
    });
    final initialized = await initialize;
    expect(initialized['result'], isA<Map>());
    _process.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'method': 'notifications/initialized',
        'params': <String, Object?>{},
      }),
    );
    await _process.stdin.flush();
    return _send(_nextId++, 'tools/list', const {});
  }

  Future<Map<String, Object?>> callTool(
    String name, [
    Map<String, Object?> arguments = const {},
  ]) => _send(_nextId++, 'tools/call', {'name': name, 'arguments': arguments});

  Future<Map<String, Object?>> _send(
    int id,
    String method,
    Map<String, Object?> params,
  ) async {
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;
    _process.stdin.writeln(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    await _process.stdin.flush();
    return completer.future.timeout(const Duration(seconds: 10));
  }

  void _onLine(String line) {
    final message = jsonDecode(line) as Map<String, Object?>;
    final id = int.tryParse('${message['id']}');
    if (id == null) return;
    final completer = _pending.remove(id);
    if (completer != null && !completer.isCompleted) {
      completer.complete(message);
    }
  }

  Future<void> close() async {
    await _process.stdin.close();
    try {
      await _process.exitCode.timeout(const Duration(seconds: 5));
    } on TimeoutException {
      _process.kill();
      await _process.exitCode;
    }
  }
}

class _FakeVmService {
  _FakeVmService(this._server);

  final HttpServer _server;
  final Map<String, int> calls = {};
  final List<List<String>> outlineSequence = [];
  var _outlineIndex = 0;

  String get uri => 'http://127.0.0.1:${_server.port}/local-token=/';

  static Future<_FakeVmService> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeVmService(server);
    server.listen(fake._handle);
    return fake;
  }

  void _handle(HttpRequest request) async {
    final socket = await WebSocketTransformer.upgrade(request);
    socket.listen((Object? raw) {
      final message = jsonDecode(raw! as String) as Map<String, Object?>;
      final method = message['method'] as String;
      calls.update(method, (count) => count + 1, ifAbsent: () => 1);
      final params = message['params'] as Map<String, Object?>? ?? const {};
      final response = switch (method) {
        'getVM' => {
          'isolates': [
            {'id': 'isolate-1', 'name': 'main'},
          ],
        },
        'getIsolate' => {'id': 'isolate-1', 'name': 'main'},
        'ext.fanny.ping' => {
          'ok': true,
          'protocol': 1,
          'methods': [
            'ping',
            'outline',
            'catalog',
            'step',
            'run',
            'runAll',
            'report',
            'close',
            'shot',
            'recording',
          ],
        },
        'ext.fanny.step' when params['action'] == 'ui.miss' => {
          'ok': false,
          'action': 'ui.miss',
          'error': 'Finder matched 0 nodes; nearMiss: key=submit',
          'outline': ['key=submit text="Submit" type=ElevatedButton'],
        },
        'ext.fanny.step' => {
          'ok': true,
          'action': params['action'],
          'result': 'value',
        },
        'ext.fanny.outline' => {
          'ok': true,
          'lines': outlineSequence.isEmpty
              ? ['key=home type=Scaffold']
              : outlineSequence[_outlineIndex < outlineSequence.length
                    ? _outlineIndex++
                    : outlineSequence.length - 1],
        },
        _ => <String, Object?>{},
      };
      socket.add(
        jsonEncode({'jsonrpc': '2.0', 'id': message['id'], 'result': response}),
      );
    });
  }

  Future<void> close() async => _server.close(force: true);
}
