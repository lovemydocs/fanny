import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  group('FlowPreconditionEvaluator', () {
    test('passes when equals matches', () {
      final context = FlowExecutionContext()
        ..addResult(
          const StepResult(
            rawResult: {},
            extracted: {'recipientSource': 'friendships'},
          ),
        );

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(
          path: r'$steps[0].recipientSource',
          equals: 'friendships',
        ),
      ], context);

      expect(failure, isNull);
    });

    test('fails when equals does not match', () {
      final context = FlowExecutionContext()
        ..addResult(
          const StepResult(
            rawResult: {},
            extracted: {'recipientSource': 'usersByFilter'},
          ),
        );

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(
          path: r'$steps[0].recipientSource',
          equals: 'friendships',
          message: 'No accepted friendships',
        ),
      ], context);

      expect(failure, isNotNull);
      expect(failure!.message, 'No accepted friendships');
    });

    test('fails notEmpty when value is null', () {
      final context = FlowExecutionContext()
        ..addResult(
          const StepResult(rawResult: {}, extracted: {'recipientId': null}),
        );

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(path: r'$steps[0].recipientId', notEmpty: true),
      ], context);

      expect(failure, isNotNull);
    });

    test('fails min when count is too low', () {
      final context = FlowExecutionContext()
        ..addResult(const StepResult(rawResult: {}, extracted: {'count': 0}));

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(path: r'$steps[0].count', min: 1),
      ], context);

      expect(failure, isNotNull);
    });

    test('evaluateOnResult checks paths on the step raw result', () {
      final failure = FlowPreconditionEvaluator.evaluateOnResult(
        [
          const FlowStepRequire(
            path: 'data.privacy',
            equals: 'Private',
            message: 'Expected privacy to be Private',
          ),
        ],
        {
          'data': {'privacy': 'Public'},
        },
      );

      expect(failure, isNotNull);
      expect(failure!.message, 'Expected privacy to be Private');
    });

    test('evaluateOnResult passes when result matches', () {
      final failure = FlowPreconditionEvaluator.evaluateOnResult(
        [const FlowStepRequire(path: 'count', min: 1)],
        {'count': 2, 'data': []},
      );

      expect(failure, isNull);
    });

    test('evaluateOnResult contains matches joined curl', () {
      final failure = FlowPreconditionEvaluator.evaluateOnResult(
        [const FlowStepRequire(path: 'curl', contains: 'users/1')],
        {
          'curl': "curl -X GET 'https://example.com/users/1'",
          'curlCommands': ["curl -X GET 'https://example.com/users/1'"],
        },
      );

      expect(failure, isNull);
    });

    test('evaluateOnResult contains matches any curlCommands entry', () {
      final failure = FlowPreconditionEvaluator.evaluateOnResult(
        [const FlowStepRequire(path: 'curlCommands', contains: 'POST')],
        {
          'curlCommands': [
            "curl -X GET 'https://example.com/users/1'",
            "curl -X POST 'https://example.com/posts'",
          ],
        },
      );

      expect(failure, isNull);
    });

    /// A `require` path is a token. It used to resolve to *itself* when it
    /// was neither `$vars.x` nor `$steps[N].y`, so the rule compared the path
    /// with the path: "status" contains an "s", and the step passed knowing
    /// nothing about the app. The `require-path-token` lint rule catches it
    /// before a run; this is a catalog that was never linted.
    test('a plain require path fails instead of matching itself', () {
      final context = FlowExecutionContext();

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(path: 'status', contains: 's'),
      ], context);

      expect(failure, isNotNull);
      expect(failure!.message, contains('status'));
    });

    test('a token path still resolves', () {
      final context = FlowExecutionContext()..vars['status'] = 'posted';

      final failure = FlowPreconditionEvaluator.evaluate([
        const FlowStepRequire(path: r'$vars.status', contains: 'post'),
      ], context);

      expect(failure, isNull);
    });

    test('a nested token path reads inside an extracted Map', () {
      final context = FlowExecutionContext()
        ..addResult(
          const StepResult(
            rawResult: {},
            extracted: {
              'page': {
                'items': [
                  {'id': 'a'},
                ],
              },
            },
          ),
        );

      expect(
        FlowPreconditionEvaluator.evaluate([
          const FlowStepRequire(path: r'$vars.page.items[0].id', equals: 'a'),
        ], context),
        isNull,
      );
      expect(
        FlowPreconditionEvaluator.evaluate([
          const FlowStepRequire(path: r'$vars.page.items[9].id', notEmpty: true),
        ], context),
        isNotNull,
        reason: 'an index past the end is a condition, not a crash',
      );
    });
  });
}
