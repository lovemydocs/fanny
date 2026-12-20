import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  group('FlowParameterInterpolator', () {
    late FlowExecutionContext ctx;

    setUp(() => ctx = FlowExecutionContext());

    test('static non-string values pass through unchanged', () {
      final params = <String, dynamic>{'itemId': 1, 'active': true};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result, {'itemId': 1, 'active': true});
    });

    test('static string values pass through unchanged', () {
      final params = <String, dynamic>{'type': 'item'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result, {'type': 'item'});
    });

    test('\$today resolves to YYYY-MM-DD of today', () {
      final params = <String, dynamic>{'date': '\$today'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      final now = DateTime.now();
      final expected =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      expect(result['date'], expected);
    });

    test('\$today+2d.day resolves to unpadded day of month', () {
      final target = DateTime.now().add(const Duration(days: 2));
      final params = <String, dynamic>{'text': r'$today+2d.day'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['text'], '${target.day}');
    });

    test('\$today-1d resolves to YYYY-MM-DD of yesterday', () {
      final target = DateTime.now().subtract(const Duration(days: 1));
      final expected =
          '${target.year.toString().padLeft(4, '0')}-'
          '${target.month.toString().padLeft(2, '0')}-'
          '${target.day.toString().padLeft(2, '0')}';
      final params = <String, dynamic>{'date': r'$today-1d'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['date'], expected);
    });

    test('\$today.year resolves to the current year', () {
      final params = <String, dynamic>{'year': r'$today.year'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['year'], '${DateTime.now().year}');
    });

    test('\$steps[0].field resolves from step 0 extracted results', () {
      ctx.addResult(const StepResult(rawResult: {}, extracted: {'spaceId': 42}));
      final params = <String, dynamic>{'id': '\$steps[0].spaceId'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['id'], 42);
    });

    test('throws InterpolationException when step index is out of range', () {
      final params = <String, dynamic>{'id': '\$steps[2].spaceId'};
      expect(
        () => FlowParameterInterpolator.interpolate(params, ctx),
        throwsA(isA<InterpolationException>()),
      );
    });

    test('throws InterpolationException when field not in extracted', () {
      ctx.addResult(const StepResult(rawResult: {}, extracted: {}));
      final params = <String, dynamic>{'id': '\$steps[0].missingField'};
      expect(
        () => FlowParameterInterpolator.interpolate(params, ctx),
        throwsA(
          isA<InterpolationException>().having(
            (e) => e.message,
            'message',
            contains('missingField'),
          ),
        ),
      );
    });

    test('mixed params: static + \$today + \$steps all in one map', () {
      ctx.addResult(const StepResult(rawResult: {}, extracted: {'eventId': 'abc'}));
      final now = DateTime.now();
      final today =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';

      final params = <String, dynamic>{
        'date': '\$today',
        'id': '\$steps[0].eventId',
        'type': 'item',
        'count': 5,
      };
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['date'], today);
      expect(result['id'], 'abc');
      expect(result['type'], 'item');
      expect(result['count'], 5);
    });

    test('\$vars.field resolves from merged extract maps', () {
      ctx.addResult(
        const StepResult(rawResult: {}, extracted: {'spaceName': 'Desk A'}),
      );
      final params = <String, dynamic>{'text': r'$vars.spaceName'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['text'], 'Desk A');
    });

    test('\$vars.field survives inserting steps before the extract', () {
      ctx.addResult(const StepResult(rawResult: {}, extracted: {}));
      ctx.addResult(
        const StepResult(rawResult: {}, extracted: {'spaceName': 'Room 1'}),
      );
      final params = <String, dynamic>{'text': r'$vars.spaceName'};
      final result = FlowParameterInterpolator.interpolate(params, ctx);
      expect(result['text'], 'Room 1');
    });

    test(r'a $vars inside a longer string is substituted', () {
      ctx.addResult(
        const StepResult(rawResult: {}, extracted: {'spaceName': 'Desk A'}),
      );
      final result = FlowParameterInterpolator.interpolate({
        'text': r'Booked $vars.spaceName for you',
      }, ctx);
      expect(result['text'], 'Booked Desk A for you');
    });

    test('an error names the step it came from', () {
      expect(
        () => FlowParameterInterpolator.interpolate({
          'text': r'$vars.spaceName',
        }, ctx, where: 'step "book"'),
        throwsA(
          isA<InterpolationException>().having(
            (e) => e.message,
            'message',
            contains('step "book"'),
          ),
        ),
      );
    });

    test('\$vars throws when field was never extracted', () {
      final params = <String, dynamic>{'text': r'$vars.spaceName'};
      expect(
        () => FlowParameterInterpolator.interpolate(params, ctx),
        throwsA(
          isA<InterpolationException>().having(
            (e) => e.message,
            'message',
            contains('spaceName'),
          ),
        ),
      );
    });
  });
}
