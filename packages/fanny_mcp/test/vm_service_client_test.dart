import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fanny_mcp/src/vm_service_client.dart';
import 'package:test/test.dart';

void main() {
  group('validateLoopbackUri', () {
    test('normalizes HTTP and preserves the authentication path', () async {
      final uri = await validateLoopbackUri('http://127.0.0.1:8181/token=/');

      expect(uri.scheme, 'ws');
      expect(uri.host, '127.0.0.1');
      expect(uri.path, '/token=/ws');
      expect(uri.port, 8181);
    });

    test(
      'accepts IPv6 loopback and localhost only when resolved locally',
      () async {
        final ipv6 = await validateLoopbackUri('http://[::1]:8181/token=/');
        final localhost = await validateLoopbackUri(
          'http://localhost:8181/token=/',
        );

        expect(ipv6.host, '::1');
        expect(localhost.host, anyOf('127.0.0.1', '::1'));
      },
    );

    test('rejects non-loopback hosts and unsupported URI components', () {
      expect(
        () => validateLoopbackUri('http://192.168.1.5:8181/token=/'),
        throwsA(isA<VmServiceException>()),
      );
      expect(
        () => validateLoopbackUri('http://example.com:8181/token=/'),
        throwsA(isA<VmServiceException>()),
      );
      expect(
        () => validateLoopbackUri('http://127.0.0.1:8181/?token=secret'),
        throwsA(isA<VmServiceException>()),
      );
    });
  });

  test('URI file errors explain how to generate a fresh value', () async {
    final temp = await Directory.systemTemp.createTemp('fanny-mcp-uri-');
    addTearDown(() => temp.delete(recursive: true));
    final path = '${temp.path}/missing-uri';
    await expectLater(
      FileVmServiceUri(path).read(),
      throwsA(
        isA<VmServiceException>().having(
          (error) => error.message,
          'message',
          contains('flutter run --vmservice-out-file="$path"'),
        ),
      ),
    );

    final emptyFile = File('${temp.path}/empty-uri');
    await emptyFile.writeAsString('');
    await expectLater(
      FileVmServiceUri(emptyFile.path).read(),
      throwsA(
        isA<VmServiceException>().having(
          (error) => error.message,
          'message',
          contains('URI file is empty'),
        ),
      ),
    );
  });

  test('refreshes a URI file and never retries a dropped mutation', () async {
    final first = await _FakeVmService.start();
    final second = await _FakeVmService.start();
    final temp = await Directory.systemTemp.createTemp('fanny-mcp-test-');
    addTearDown(() async {
      await first.close();
      await second.close();
      await temp.delete(recursive: true);
    });
    final uriFile = File('${temp.path}/vm-uri');
    await uriFile.writeAsString(first.uri);
    final client = FannyVmClient(uriSource: FileVmServiceUri(uriFile.path));
    addTearDown(client.close);

    expect((await client.call('ping'))['ok'], isTrue);
    expect(first.calls['ext.fanny.ping'], 2);

    await uriFile.writeAsString(second.uri);
    await second.dropNextStep();
    await expectLater(
      client.call('step', params: const {'action': 'ui.tap'}),
      throwsA(
        isA<VmServiceException>().having(
          (error) => error.message,
          'message',
          contains('Action result unknown'),
        ),
      ),
    );
    expect(second.calls['ext.fanny.ping'], 1);
    expect(second.calls['ext.fanny.step'], 1);

    await uriFile.writeAsString(second.uri);
    expect((await client.call('outline'))['ok'], isTrue);
    expect(second.calls['ext.fanny.outline'], 1);
    expect(second.calls['ext.fanny.ping'], 2);
    expect(second.calls['ext.fanny.step'], 1);
    expect(first.calls['ext.fanny.step'], isNull);
  });
}

class _FakeVmService {
  _FakeVmService(this._server);

  final HttpServer _server;
  final Map<String, int> calls = {};
  bool _dropStep = false;

  String get uri => 'http://127.0.0.1:${_server.port}/local-token=/';

  static Future<_FakeVmService> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final fake = _FakeVmService(server);
    server.listen(fake._handle);
    return fake;
  }

  Future<void> dropNextStep() async {
    _dropStep = true;
  }

  void _handle(HttpRequest request) async {
    final socket = await WebSocketTransformer.upgrade(request);
    socket.listen((Object? raw) {
      final message = jsonDecode(raw! as String) as Map<String, Object?>;
      final method = message['method'] as String;
      calls.update(method, (count) => count + 1, ifAbsent: () => 1);
      if (method == 'ext.fanny.step' && _dropStep) {
        _dropStep = false;
        unawaited(socket.close());
        return;
      }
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
        'ext.fanny.outline' => {
          'ok': true,
          'count': 1,
          'lines': ['key=home type=Scaffold'],
        },
        'ext.fanny.step' => {'ok': true, 'action': 'ui.tap', 'result': null},
        _ => <String, Object?>{},
      };
      socket.add(
        jsonEncode({'jsonrpc': '2.0', 'id': message['id'], 'result': response}),
      );
    });
  }

  Future<void> close() async => _server.close(force: true);
}
