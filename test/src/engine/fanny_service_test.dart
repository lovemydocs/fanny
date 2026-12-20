import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _smoke = FlowDefinition(
  id: 'smoke',
  name: 'Smoke',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(
      id: 'read',
      name: 'Read the title',
      action: 'ui.readText',
      params: {'key': 'homeTitle'},
    ),
  ],
);

const _wipe = FlowDefinition(
  id: 'wipe',
  name: 'Wipe data',
  layer: FlowLayer.ui,
  mutates: true,
  steps: [FlowStep(id: 'tap', name: 'Tap wipe', action: 'ui.tap', params: {})],
);

void main() {
  setUp(() {
    FlowHandlerRegistry.instance.clear();
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
    FlowCatalog.replace(const [_smoke, _wipe]);
    FlowRunArchive.clear();
    FlowRecordArchive.clear();
  });

  tearDown(() {
    FlowCatalog.replace(const []);
    FlowRunArchive.clear();
    FlowRecordArchive.clear();
  });

  group('ping', () {
    test('reports the protocol, the methods and what is loaded', () async {
      final body = await FannyService.handle('ext.fanny.ping', const {});

      expect(body['ok'], isTrue);
      expect(body['protocol'], FannyService.protocolVersion);
      expect(body['methods'], FannyService.methods);
      expect(body['flows'], 2);
      expect(body['actions'], contains('ui.tap'));
      expect(body['isRunning'], isFalse);
      expect(body['hasRun'], isFalse);
      expect(body['hasRecording'], isFalse);
    });

    test('says what a host action takes, when its host said so', () async {
      FlowHandlerRegistry.instance.register(
        'app.http',
        (_) async => const {},
        spec: const FannyActionSpec(
          description: 'One HTTP request through the host client',
          requiredParams: {'url'},
          optionalParams: {'method'},
          returns: {'statusCode'},
        ),
      );
      FlowHandlerRegistry.instance.register('app.quiet', (_) async => const {});

      final body = await FannyService.handle('ping', const {});
      final specs = body['actionSpecs'] as Map<String, Object?>;

      expect(specs['app.http'], {
        'description': 'One HTTP request through the host client',
        'requiredParams': ['url'],
        'optionalParams': ['method'],
        'returns': ['statusCode'],
      });
      expect(body['actions'], contains('app.quiet'));
      expect(
        specs.containsKey('app.quiet'),
        isFalse,
        reason: 'an action registered without a spec has nothing to say, '
            'and an empty entry would read as "takes no params"',
      );
    });

    test('answers with or without the ext.fanny. prefix', () async {
      final bare = await FannyService.handle('ping', const {});

      expect(bare['ok'], isTrue);
    });
  });

  test('an unknown method names the ones that exist', () async {
    final body = await FannyService.handle('ext.fanny.nope', const {});

    expect(body['ok'], isFalse);
    expect(body['error'], contains('outline'));
  });

  test('catalog carries the metadata a caller needs to be careful', () async {
    final body = await FannyService.handle('catalog', const {});

    final flows = (body['flows']! as List).cast<Map<String, Object?>>();
    expect(flows.map((f) => f['id']), ['smoke', 'wipe']);
    expect(flows.last['mutates'], isTrue);
    expect(flows.first['actions'], ['ui.readText']);
  });

  group('outline', () {
    testWidgets('returns the rows for the live screen', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: Text('Inbox zero', key: ValueKey('homeTitle'))),
        ),
      );
      await tester.pump();

      final body = await FannyService.handle('outline', const {});

      expect(body['ok'], isTrue);
      expect(body['count'], greaterThan(0));
      expect((body['lines']! as List).join('\n'), contains('key=homeTitle'));
    });
  });

  group('step', () {
    test('without an action, it says so', () async {
      final body = await FannyService.handle('step', const {});

      expect(body['ok'], isFalse);
      expect(body['error'], contains('ui.tap'));
    });

    test('an unregistered action names the registered ones', () async {
      final body = await FannyService.handle('step', const {
        'action': 'app.nope',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('ui.readText'));
    });

    test('a finder next to "action" is named, not waited on', () async {
      final body = await FannyService.handle('step', const {
        'action': 'ui.tap',
        'key': 'homeTitle',
      });

      expect(body['ok'], isFalse);
      expect('${body['error']}', contains('inside "params"'));
      expect('${body['error']}', contains('key'));
    });

    test('isolateId is not mistaken for a finder', () async {
      // Every call carries it, and an action that needs no params must not be
      // turned away because the transport added one key of its own.
      final body = await FannyService.handle('step', const {
        'action': 'ui.nope',
        'isolateId': 'isolates/1',
      });

      expect('${body['error']}', contains('No handler'));
    });

    test('params that are not a JSON object', () async {
      final body = await FannyService.handle('step', const {
        'action': 'ui.tap',
        'params': '"homeTitle"',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('JSON object'));
    });

    testWidgets('runs one action against the live tree', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: Text('Inbox zero', key: ValueKey('homeTitle'))),
        ),
      );
      await tester.pump();

      final body = await FannyService.handle('step', const {
        'action': 'ui.readText',
        'params': '{"key": "homeTitle"}',
      });

      expect(body['ok'], isTrue);
      expect((body['result']! as Map)['text'], 'Inbox zero');
    });

    // A finder that misses waits on frames, which the automated binding does
    // not produce, so this takes the other road into the same catch: a handler
    // that rejects its params before it ever looks at the tree.
    testWidgets('a failed step comes back with the outline, not a crash', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: Text('Inbox zero', key: ValueKey('homeTitle'))),
        ),
      );
      await tester.pump();

      final body = await FannyService.handle('step', const {
        'action': 'ui.enterText',
        'params': '{"key": "homeTitle"}',
      });

      expect(body['ok'], isFalse);
      expect(body['action'], 'ui.enterText');
      expect(body['error'], contains('text is required'));
      expect((body['outline']! as List).join('\n'), contains('key=homeTitle'));
    });
  });

  group('run', () {
    test('needs a flowId or a catalog', () async {
      final body = await FannyService.handle('run', const {});

      expect(body['ok'], isFalse);
      expect(body['error'], contains('flowId'));
    });

    test('an unknown flowId lists the loaded ones', () async {
      final body = await FannyService.handle('run', const {'flowId': 'nope'});

      expect(body['ok'], isFalse);
      expect(body['error'], contains('smoke'));
    });

    test('a flow that mutates needs confirm=true', () async {
      final body = await FannyService.handle('run', const {'flowId': 'wipe'});

      expect(body['ok'], isFalse);
      expect(body['error'], contains('mutates'));
      expect(body['error'], contains('confirm=true'));
    });

    test('a catalog that does not lint comes back with the rule', () async {
      final body = await FannyService.handle('run', const {
        'json':
            '{"flows": [{"id": "x", "name": "X", "layer": "ui", "steps": '
            '[{"id": "s", "name": "S", "action": "ui.tap", "params": {}}]}]}',
      });

      expect(body['ok'], isFalse);
      // ui.tap with no finder is exactly what the linter is for.
      expect(body['error'], contains('does not lint'));
      // The message is for a person; the list is for whatever has to fix it.
      final lint = body['lint']! as List<Object?>;
      final first = lint.first! as Map<String, Object?>;
      expect(first['rule'], 'missing-finder');
      expect(first['stepId'], 's');
    });

    test('the whole response encodes, lint included', () async {
      // Everything here is handed to jsonEncode by the service extension, so
      // an object that slipped into the body only fails on a real device.
      final body = await FannyService.handle('run', const {
        'json':
            '{"flows": [{"id": "x", "name": "X", "layer": "ui", "steps": '
            '[{"id": "s", "name": "S", "action": "ui.tap", "params": {}}]}]}',
      });

      expect(() => jsonEncode(body), returnsNormally);
    });
  });

  group('report', () {
    test('an empty archive is an answer, not an error', () async {
      final body = await FannyService.handle('report', const {});

      expect(body['ok'], isFalse);
      expect(body['error'], contains('Nothing has run'));
    });

    test('an unknown format says which ones exist', () async {
      FlowRunArchive.record(
        const FlowRunnerStateFlowCompleted(flow: _smoke, completedSteps: []),
      );

      final body = await FannyService.handle('report', const {
        'format': 'yaml',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('junit'));
    });
  });

  group('recording', () {
    test('status when nothing is happening', () async {
      final body = await FannyService.handle('recording', const {});

      expect(body['ok'], isTrue);
      expect(body['isRecording'], isFalse);
      expect(body['steps'], 0);
      expect(body['hasLatest'], isFalse);
    });

    test('latest with nothing kept points at how to get one', () async {
      final body = await FannyService.handle('recording', const {
        'action': 'latest',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('Record'));
    });

    test('latest hands back the archived catalog', () async {
      FlowRecordArchive.record('{"flows": []}', steps: 4);

      final body = await FannyService.handle('recording', const {
        'action': 'latest',
      });

      expect(body['ok'], isTrue);
      expect(body['steps'], 4);
      expect(body['catalog'], '{"flows": []}');
      expect(body['recordedAt'], isNotNull);
    });

    test('stopping when nothing is recording', () async {
      final body = await FannyService.handle('recording', const {
        'action': 'stop',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('Not recording'));
    });

    test('an unknown action names the ones that exist', () async {
      final body = await FannyService.handle('recording', const {
        'action': 'rewind',
      });

      expect(body['ok'], isFalse);
      expect(body['error'], contains('start, stop or latest'));
    });
  });

  test('registering the extensions twice is a no-op', () {
    registerFannyServiceExtensions();
    expect(FannyService.isRegistered, isTrue);

    registerFannyServiceExtensions();
    expect(FannyService.isRegistered, isTrue);
  });
}
