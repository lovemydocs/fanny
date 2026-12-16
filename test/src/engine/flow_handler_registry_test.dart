import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  setUp(() {
    FlowHandlerRegistry.instance.clear();
    FlowCatalog.replace(const []);
  });
  tearDown(() {
    FlowHandlerRegistry.instance.clear();
    FlowCatalog.replace(const []);
  });

  group('FlowHandlerRegistry', () {
    test('get returns registered handler', () async {
      FlowHandlerRegistry.instance.register(
        'test.action',
        (_) async => {'ok': true},
      );
      final handler = FlowHandlerRegistry.instance.get('test.action');
      final result = await handler({});
      expect(result, {'ok': true});
    });

    test('get throws UnregisteredActionException for unknown action', () {
      expect(
        () => FlowHandlerRegistry.instance.get('missing.action'),
        throwsA(
          isA<UnregisteredActionException>().having(
            (e) => e.action,
            'action',
            'missing.action',
          ),
        ),
      );
    });

    test('UnregisteredActionException.toString includes action name', () {
      const e = UnregisteredActionException('foo.bar');
      expect(e.toString(), contains('foo.bar'));
    });

    test(
      'registering the same action twice overwrites the previous handler',
      () async {
        FlowHandlerRegistry.instance.register('a', (_) async => {'v': 1});
        FlowHandlerRegistry.instance.register('a', (_) async => {'v': 2});
        final result = await FlowHandlerRegistry.instance.get('a')({});
        expect(result['v'], 2);
      },
    );

    test('unknownActionsIn lists typos before run', () {
      FlowHandlerRegistry.instance.register(
        'ui.tap',
        (_) async => {'ok': true},
      );
      final flows = [
        const FlowDefinition(
          id: 'book',
          name: 'Book',
          steps: [
            FlowStep(id: '1', name: 'Tap', action: 'ui.tap', params: {}),
            FlowStep(id: '2', name: 'Typo', action: 'ui.tpa', params: {}),
          ],
        ),
      ];
      FlowCatalog.replace(flows);
      expect(FlowCatalog.unknownActions, ['ui.tpa']);
    });

    test('unknownActionsIn walks ui.runFlow children', () {
      FlowHandlerRegistry.instance.register(
        'ui.tap',
        (_) async => {'ok': true},
      );
      final flows = [
        const FlowDefinition(
          id: 'parent',
          name: 'Parent',
          steps: [
            FlowStep(
              id: 'run',
              name: 'Run child',
              action: 'ui.runFlow',
              params: {'flowId': 'child'},
            ),
          ],
        ),
        const FlowDefinition(
          id: 'child',
          name: 'Child',
          hidden: true,
          steps: [
            FlowStep(id: 'bad', name: 'Bad', action: 'ui.tpa', params: {}),
          ],
        ),
      ];
      FlowCatalog.replace(flows);
      expect(FlowCatalog.unknownActions, ['ui.tpa']);
      expect(FlowCatalog.unknownActions, isNot(contains('ui.runFlow')));
    });
  });

  group('registerFannyUiHandlers', () {
    test('registers exactly fannyUiActions', () {
      final registry = FlowHandlerRegistry.instance;
      registry.clear();
      addTearDown(registry.clear);

      registerFannyUiHandlers(registry);

      expect(registry.registeredActions, fannyUiActions);
      expect(
        registry.isRegistered(fannyRunFlowAction),
        isFalse,
        reason: 'ui.runFlow is inlined by the expander, not dispatched',
      );
    });
  });
}
