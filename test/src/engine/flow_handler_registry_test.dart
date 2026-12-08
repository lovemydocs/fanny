import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  setUp(() => FlowHandlerRegistry.instance.clear());
  tearDown(() => FlowHandlerRegistry.instance.clear());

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
      final e = const UnregisteredActionException('foo.bar');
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
  });
}
