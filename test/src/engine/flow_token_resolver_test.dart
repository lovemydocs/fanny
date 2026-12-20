import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// The one grammar every `$token` goes through.
///
/// Three passes used to own a regex each, so the same `$` meant three
/// different things depending on where it was written. These are the cases
/// that were silently wrong: a token inside a sentence stayed literal, a
/// nested path threw, and a lone `$params.x` arrived as a String.
void main() {
  group('FlowTokenResolver', () {
    late FlowExecutionContext ctx;

    setUp(() => ctx = FlowExecutionContext());

    FlowTokenScope runScope() =>
        FlowParameterInterpolator.scopeFor(ctx, where: 'step "s"');

    group('a token inside a longer string', () {
      test('resolves and stringifies', () {
        ctx.addResult(const StepResult(rawResult: {}, extracted: {'id': 42}));
        expect(
          FlowTokenResolver.resolveString(
            r'user-$vars.id@example.com',
            runScope(),
          ),
          'user-42@example.com',
        );
      });

      test('resolves every token in the string', () {
        ctx.addResult(
          const StepResult(
            rawResult: {},
            extracted: {'first': 'Ada', 'last': 'Lovelace'},
          ),
        );
        expect(
          FlowTokenResolver.resolveString(
            r'$vars.first $vars.last <$vars.first@example.com>',
            runScope(),
          ),
          'Ada Lovelace <Ada@example.com>',
        );
      });

      test(r'$today in a sentence', () {
        final now = DateTime.now();
        expect(
          FlowTokenResolver.resolveString(r'Due $today.day of the month', runScope()),
          'Due ${now.day} of the month',
        );
      });

      test('ends at the first character that cannot be part of it', () {
        ctx.addResult(const StepResult(rawResult: {}, extracted: {'n': 1}));
        expect(
          FlowTokenResolver.resolveString(r'[$vars.n] of 3', runScope()),
          '[1] of 3',
        );
      });
    });

    group('a whole-string token', () {
      test('keeps the value type', () {
        ctx.addResult(
          const StepResult(rawResult: {}, extracted: {'count': 3}),
        );
        expect(FlowTokenResolver.resolveString(r'$vars.count', runScope()), 3);
      });

      test('keeps a list whole', () {
        ctx.addResult(
          const StepResult(
            rawResult: {},
            extracted: {
              'ids': [1, 2],
            },
          ),
        );
        expect(FlowTokenResolver.resolveString(r'$vars.ids', runScope()), [
          1,
          2,
        ]);
      });
    });

    group('a nested path', () {
      test('walks into an extracted Map', () {
        ctx.addResult(
          const StepResult(
            rawResult: {},
            extracted: {
              'user': {'name': 'Ada'},
            },
          ),
        );
        expect(
          FlowTokenResolver.resolveString(r'$vars.user.name', runScope()),
          'Ada',
        );
      });

      test('indexes a list', () {
        ctx.addResult(
          const StepResult(
            rawResult: {},
            extracted: {
              'page': {
                'items': [
                  {'id': 'a'},
                  {'id': 'b'},
                ],
              },
            },
          ),
        );
        expect(
          FlowTokenResolver.resolveString(r'$steps[0].page.items[1].id', runScope()),
          'b',
        );
      });

      test('a flat key with a dot in it still wins', () {
        // An `extract` may write "a.b" as one name, and that used to be the
        // only way `$vars.a.b` was read.
        ctx.addResult(
          const StepResult(rawResult: {}, extracted: {'a.b': 'flat'}),
        );
        expect(
          FlowTokenResolver.resolveString(r'$vars.a.b', runScope()),
          'flat',
        );
      });
    });

    group('a value nothing wrote', () {
      test('names the token, the step and what is available', () {
        ctx.addResult(
          const StepResult(rawResult: {}, extracted: {'jobId': 'j1'}),
        );
        expect(
          () => FlowTokenResolver.resolveString(r'$vars.jobID', runScope()),
          throwsA(
            isA<InterpolationException>().having(
              (e) => e.message,
              'message',
              allOf(
                contains(r'$vars.jobID'),
                contains('step "s"'),
                contains('jobId'),
              ),
            ),
          ),
        );
      });

      test('a path into nothing names the path, not just the key', () {
        ctx.addResult(
          const StepResult(
            rawResult: {},
            extracted: {
              'user': {'name': 'Ada'},
            },
          ),
        );
        expect(
          () => FlowTokenResolver.resolveString(r'$vars.user.nmae', runScope()),
          throwsA(
            isA<InterpolationException>().having(
              (e) => e.message,
              'message',
              allOf(contains('"user"'), contains('.nmae')),
            ),
          ),
          reason: 'resolving to a quiet null is the bug, not the fix',
        );
      });

      test('throws from inside a longer string too', () {
        expect(
          () => FlowTokenResolver.resolveString(r'id=$vars.nope!', runScope()),
          throwsA(isA<InterpolationException>()),
        );
      });
    });

    group('a scope leaves what it does not own alone', () {
      test(r'the expander keeps $vars literal', () {
        final scope = FlowTokenScope.params(
          const {'a': 1},
          where: 'ui.runFlow "r"',
        );
        expect(
          FlowTokenResolver.resolveString(r'$vars.id', scope),
          r'$vars.id',
        );
        expect(
          FlowTokenResolver.resolveString(r'x-$vars.id-$params.a', scope),
          r'x-$vars.id-1',
        );
      });

      test(r'the run keeps $params literal', () {
        expect(
          FlowTokenResolver.resolveString(r'$params.a', runScope()),
          r'$params.a',
        );
      });
    });

    group('resolveToken', () {
      test('takes one token and nothing else', () {
        ctx.addResult(const StepResult(rawResult: {}, extracted: {'n': 2}));
        final scope = runScope();
        expect(FlowTokenResolver.resolveToken(r'$vars.n', scope), 2);
        expect(FlowTokenResolver.resolveToken('status', scope), isNull);
        expect(FlowTokenResolver.resolveToken(r'n=$vars.n', scope), isNull);
        expect(FlowTokenResolver.resolveToken(r'$vars.', scope), isNull);
      });

      test('a missing value is null, not a throw', () {
        expect(
          FlowTokenResolver.resolveToken(r'$vars.nope', runScope()),
          isNull,
        );
      });
    });

    group('tokensIn', () {
      test('names only the first path segment', () {
        final tokens = FlowTokenResolver.tokensIn(r'$vars.user.name');
        expect(tokens, hasLength(1));
        expect(tokens.single.kind, FlowTokenKind.vars);
        expect(tokens.single.path, 'user.name');
        expect(tokens.single.name, 'user');
      });

      test('finds a token inside a longer string', () {
        final tokens = FlowTokenResolver.tokensIn(
          r'user-$vars.id@example.com',
        );
        expect(tokens.map((t) => t.name), ['id']);
      });

      test(r'reads $steps index and $today offset', () {
        final steps = FlowTokenResolver.tokensIn(r'$steps[3].a').single;
        expect(steps.stepIndex, 3);
        final today = FlowTokenResolver.tokensIn(r'$today-2d.month').single;
        expect(today.dayOffset, -2);
        expect(today.dateField, 'month');
      });
    });
  });
}
