import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// A one-step UI flow, with [params] and anything else merged in.
Map<String, Object?> _flow(
  String action, {
  Map<String, Object?> params = const {'key': 'target'},
  Map<String, Object?> step = const {},
  Map<String, Object?> flow = const {},
  String id = 'demo',
}) {
  return {
    'flows': [
      {
        'id': id,
        'name': 'Demo',
        'layer': 'ui',
        ...flow,
        'steps': [
          {'id': 'one', 'name': 'One', 'action': action, 'params': params},
          ...?step['extraSteps'] as List<Object?>?,
        ],
      },
    ],
  };
}

List<FlowLintIssue> _lint(
  Map<String, Object?> catalog, {
  Set<String> hostActions = const {},
  Set<String> knownFlowIds = const {},
}) {
  return FlowCatalogLint.run(
    {'catalog.json': catalog},
    hostActions: hostActions,
    knownFlowIds: knownFlowIds,
  );
}

Set<String> _rules(List<FlowLintIssue> issues) =>
    issues.map((i) => i.rule).toSet();

void main() {
  group('FlowCatalogLint accepts', () {
    test('a well-formed flow', () {
      expect(_lint(_flow('ui.tap')), isEmpty);
    });

    test('an app.* action when no host actions are given', () {
      expect(_lint(_flow('app.anything', params: const {})), isEmpty);
    });

    test('require paths that are tokens', () {
      final issues = _lint({
        'flows': [
          {
            'id': 'demo',
            'name': 'Demo',
            'layer': 'ui',
            'steps': [
              {
                'id': 'make',
                'name': 'Make',
                'action': 'app.suggest',
                'params': <String, Object?>{},
                'extract': {'title': 'title'},
              },
              {
                'id': 'one',
                'name': 'One',
                'action': 'ui.tap',
                'params': {'key': 'target'},
                'require': [
                  {'path': r'$vars.title', 'notEmpty': true},
                  {'path': r'$steps[0].title', 'notEmpty': true},
                ],
              },
            ],
          },
        ],
      });
      expect(issues, isEmpty);
    });

    test('an empty enterText, which clears the field', () {
      final issues = _lint(
        _flow('ui.enterText', params: const {'key': 'noteField', 'text': ''}),
      );
      expect(issues, isEmpty);
    });

    test('a finderless action with no finder', () {
      expect(_lint(_flow('ui.back', params: const {})), isEmpty);
      expect(_lint(_flow('ui.hideKeyboard', params: const {})), isEmpty);
    });

    test('a runFlow into a flow loaded elsewhere', () {
      final issues = _lint(
        _flow('ui.runFlow', params: const {'flowId': 'loaded_elsewhere'}),
        knownFlowIds: const {'loaded_elsewhere'},
      );
      expect(issues, isEmpty);
    });
  });

  group('FlowCatalogLint reports', () {
    test('an unknown ui.* action', () {
      final issues = _lint(_flow('ui.tpa'));
      expect(_rules(issues), {'unknown-action'});
      expect(issues.single.isError, isTrue);
      expect(issues.single.stepId, 'one');
    });

    test('an app.* action the host does not register', () {
      final issues = _lint(
        _flow('app.missing', params: const {}),
        hostActions: const {'app.real'},
      );
      expect(_rules(issues), {'unknown-action'});
    });

    test('a step that names no widget', () {
      final issues = _lint(_flow('ui.tap', params: const {}));
      expect(_rules(issues), {'missing-finder'});
    });

    test('a missing required param', () {
      final issues = _lint(_flow('ui.drag', params: const {'fromKey': 'a'}));
      expect(_rules(issues), {'missing-param'});
      expect(issues.single.message, contains('toKey'));
    });

    test('an empty required param that may not be empty', () {
      final issues = _lint(
        _flow('ui.drag', params: const {'fromKey': 'a', 'toKey': ''}),
      );
      expect(_rules(issues), {'missing-param'});
      expect(issues.single.message, contains('non-empty'));
    });

    test('params that must differ but do not', () {
      final issues = _lint(
        _flow('ui.drag', params: const {'fromKey': 'a', 'toKey': 'a'}),
      );
      expect(_rules(issues), {'same-param'});
    });

    test('a direction typo that silently becomes down', () {
      final issues = _lint(
        _flow(
          'ui.scrollUntilVisible',
          params: const {'key': 'target', 'direction': 'downward'},
        ),
      );
      expect(_rules(issues), {'bad-enum-param'});
      expect(issues.single.message, contains('silently becomes'));
    });

    test('a button value that silently taps primary', () {
      final issues = _lint(
        _flow(
          'ui.confirmDialog',
          params: const {
            'dialogType': 'AppDialog',
            'primaryType': 'AppPrimaryButton',
            'button': 'cancel',
          },
        ),
      );
      expect(_rules(issues), {'bad-enum-param'});
    });

    test('a swipe with no direction, as a warning only', () {
      final issues = _lint(_flow('ui.swipe', params: const {}));
      expect(_rules(issues), {'missing-direction'});
      expect(issues.single.isError, isFalse);
    });

    test('a runFlow with no such flow', () {
      final issues = _lint(
        _flow('ui.runFlow', params: const {'flowId': 'nope'}),
      );
      expect(_rules(issues), {'unknown-flow-id'});
    });

    test('repeat on a runFlow', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'parent',
              'name': 'Parent',
              'steps': [
                {
                  'id': 'call',
                  'name': 'Call',
                  'action': 'ui.runFlow',
                  'params': {'flowId': 'child'},
                  'repeat': {'times': 2},
                },
              ],
            },
            {
              'id': 'child',
              'name': 'Child',
              'hidden': true,
              'steps': [
                {
                  'id': 'tap',
                  'name': 'Tap',
                  'action': 'ui.tap',
                  'params': {'key': 'a'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'repeat-on-runflow'});
    });

    test('a runFlow cycle', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'a',
              'name': 'A',
              'steps': [
                {
                  'id': 'toB',
                  'name': 'To B',
                  'action': 'ui.runFlow',
                  'params': {'flowId': 'b'},
                },
              ],
            },
            {
              'id': 'b',
              'name': 'B',
              'hidden': true,
              'steps': [
                {
                  'id': 'toA',
                  'name': 'To A',
                  'action': 'ui.runFlow',
                  'params': {'flowId': 'a'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'runflow-cycle'});
    });

    /// `require` resolves `$vars` and `$steps` and nothing else, so a plain
    /// path used to be compared as its own text: "status" contains an "s",
    /// and the step passed for a reason that had nothing to do with the app.
    test('a require path that is not a token', () {
      final issues = _lint({
        'flows': [
          {
            'id': 'demo',
            'name': 'Demo',
            'layer': 'ui',
            'steps': [
              {
                'id': 'one',
                'name': 'One',
                'action': 'ui.tap',
                'params': {'key': 'target'},
                'require': [
                  {'path': 'status', 'contains': 's'},
                ],
              },
            ],
          },
        ],
      });
      expect(_rules(issues), {'require-path-token'});
      expect(
        issues.single.message,
        contains(r'"$vars.status"'),
        reason: 'the message has to say what to write instead',
      );
    });

    test('a require path that is half a token', () {
      // `$vars.` matches the old startsWith check and resolves to nothing,
      // so the rule would fail on a value it never read.
      final issues = _lint({
        'flows': [
          {
            'id': 'demo',
            'name': 'Demo',
            'layer': 'ui',
            'steps': [
              {
                'id': 'one',
                'name': 'One',
                'action': 'ui.tap',
                'params': {'key': 'target'},
                'require': [
                  {'path': r'$steps[0]', 'notEmpty': true},
                ],
              },
            ],
          },
        ],
      });
      expect(_rules(issues), contains('require-path-token'));
    });

    test('a matches pattern Dart cannot read', () {
      final issues = _lint({
        'flows': [
          {
            'id': 'demo',
            'name': 'Demo',
            'layer': 'ui',
            'steps': [
              {
                'id': 'one',
                'name': 'One',
                'action': 'ui.tap',
                'params': {'key': 'target'},
                'expect': [
                  {'path': 'status', 'matches': '[unclosed'},
                ],
              },
            ],
          },
        ],
      });
      expect(_rules(issues), {'invalid-regex'});
      expect(issues.single.message, contains('[unclosed'));
    });

    test('a host action that declares what it takes', () {
      Map<String, Object?> catalog(Map<String, Object?> params) => {
        'flows': [
          {
            'id': 'demo',
            'name': 'Demo',
            'steps': [
              {
                'id': 'call',
                'name': 'Call',
                'action': 'app.http',
                'params': params,
              },
            ],
          },
        ],
      };
      const specs = {
        'app.http': FannyActionSpec(requiredParams: {'url'}),
      };

      expect(
        _rules(
          FlowCatalogLint.run(
            {'catalog.json': catalog(const {'method': 'GET'})},
            hostActions: const {'app.http'},
            hostSpecs: specs,
          ),
        ),
        {'missing-param'},
      );
      expect(
        FlowCatalogLint.run(
          {'catalog.json': catalog(const {'url': 'https://example.com'})},
          hostActions: const {'app.http'},
          hostSpecs: specs,
        ),
        isEmpty,
      );
      expect(
        FlowCatalogLint.run(
          {'catalog.json': catalog(const {'method': 'GET'})},
          hostActions: const {'app.http'},
        ),
        isEmpty,
        reason: 'an action with no spec is accepted as it always was',
      );
    });

    test(r'a $vars nothing extracted', () {
      final issues = _lint(
        _flow(
          'ui.enterText',
          params: const {'key': 'noteField', 'text': r'$vars.title'},
        ),
      );
      expect(_rules(issues), {'unknown-var'});
      expect(issues.single.message, contains('title'));
    });

    test(r'a $vars inside a longer string', () {
      // The runtime resolves a token in the middle of a sentence, so the
      // lint has to read it there too or it blesses a broken flow.
      final issues = _lint(
        _flow(
          'ui.enterText',
          params: const {'key': 'f', 'text': r'Note for $vars.title today'},
        ),
      );
      expect(_rules(issues), {'unknown-var'});
      expect(issues.single.message, contains('title'));
    });

    test(r'a nested $vars path names the extract key, not the whole path', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'order',
              'name': 'Order',
              'steps': [
                {
                  'id': 'make',
                  'name': 'Make',
                  'action': 'app.suggest',
                  'params': <String, Object?>{},
                  'extract': {'user': 'user'},
                },
                {
                  'id': 'use',
                  'name': 'Use',
                  'action': 'ui.enterText',
                  'params': {'key': 'f', 'text': r'$vars.user.name'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), isEmpty);
    });

    test(r'a $vars used before the step that extracts it', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'order',
              'name': 'Order',
              'steps': [
                {
                  'id': 'use',
                  'name': 'Use',
                  'action': 'ui.enterText',
                  'params': {'key': 'f', 'text': r'$vars.title'},
                },
                {
                  'id': 'make',
                  'name': 'Make',
                  'action': 'app.suggest',
                  'params': <String, Object?>{},
                  'extract': {'title': 'title'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'unknown-var'});
    });

    test(r'a $params the caller never passes', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'parent',
              'name': 'Parent',
              'steps': [
                {
                  'id': 'call',
                  'name': 'Call',
                  'action': 'ui.runFlow',
                  'params': {'flowId': 'frag'},
                },
              ],
            },
            {
              'id': 'frag',
              'name': 'Fragment',
              'hidden': true,
              'steps': [
                {
                  'id': 'tap',
                  'name': 'Tap',
                  'action': 'ui.tap',
                  'params': {'key': r'$params.fromKey'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'unknown-param'});
      expect(issues.single.message, contains('fromKey'));
    });

    test('a duplicate flow id across catalogs', () {
      final issues = FlowCatalogLint.run({
        'a.json': _flow('ui.tap'),
        'b.json': _flow('ui.tap'),
      });
      expect(_rules(issues), {'duplicate-flow-id'});
    });

    test('a duplicate step id', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'dupes',
              'name': 'Dupes',
              'steps': [
                {
                  'id': 'same',
                  'name': 'One',
                  'action': 'ui.tap',
                  'params': {'key': 'a'},
                },
                {
                  'id': 'same',
                  'name': 'Two',
                  'action': 'ui.tap',
                  'params': {'key': 'b'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'duplicate-step-id'});
    });

    test('a tap on the text just typed', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'typing',
              'name': 'Typing',
              'steps': [
                {
                  'id': 'type',
                  'name': 'Type',
                  'action': 'ui.enterText',
                  'params': {'key': 'field', 'text': 'Save'},
                },
                {
                  'id': 'tap',
                  'name': 'Tap',
                  'action': 'ui.tap',
                  'params': {'text': 'Save'},
                },
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'tap-after-enter-text'});
      expect(issues.single.isError, isFalse);
      expect(issues.single.stepId, 'tap');
    });

    test('a hidden fragment nothing calls', () {
      final issues = _lint(_flow('ui.tap', flow: const {'hidden': true}));
      expect(_rules(issues), {'unused-fragment'});
      expect(issues.single.isError, isFalse);
    });

    test('a catalog that is not a flows object', () {
      expect(_rules(FlowCatalogLint.run({'a.json': 'nope'})), {
        'catalog-shape',
      });
      expect(_rules(FlowCatalogLint.run({'a.json': <String, Object?>{}})), {
        'catalog-shape',
      });
    });

    test('a step with no action', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'f',
              'name': 'F',
              'steps': [
                {'id': 'one', 'name': 'One'},
              ],
            },
          ],
        },
      });
      expect(_rules(issues), {'step-shape'});
    });
  });

  group('an issue as JSON', () {
    test('carries the fields a tool filters on', () {
      const issue = FlowLintIssue(
        rule: 'unknown-action',
        severity: FlowLintSeverity.error,
        message: 'Unknown action "ui.tpa".',
        path: 'assets/dev_flows/a.json',
        flowId: 'x',
        stepId: 's',
      );

      expect(issue.toJson(), {
        'rule': 'unknown-action',
        'severity': 'error',
        'message': 'Unknown action "ui.tpa".',
        'path': 'assets/dev_flows/a.json',
        'flowId': 'x',
        'stepId': 's',
      });
    });

    test('omits the location it does not have, rather than sending null', () {
      const issue = FlowLintIssue(
        rule: 'assets-not-declared',
        severity: FlowLintSeverity.warning,
        message: 'not declared',
        path: 'pubspec.yaml',
      );
      final json = issue.toJson();

      expect(json.containsKey('flowId'), isFalse);
      expect(json.containsKey('stepId'), isFalse);
      expect(json['severity'], 'warning');
    });

    test('every issue the linter produces survives jsonEncode', () {
      // The CLI's --json and a service response both encode these. An issue
      // that is not encodable fails at the point a caller needs it most.
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'x',
              'name': 'X',
              'steps': [
                {
                  'id': 's',
                  'name': 'S',
                  'action': 'ui.tap',
                  'params': <String, Object?>{},
                },
              ],
            },
          ],
        },
      });

      expect(issues, isNotEmpty);
      expect(
        () => jsonEncode([for (final issue in issues) issue.toJson()]),
        returnsNormally,
      );
    });
  });

  group('FlowCatalogLint reporting', () {
    test('puts errors before warnings', () {
      final issues = FlowCatalogLint.run({
        'catalog.json': {
          'flows': [
            {
              'id': 'mixed',
              'name': 'Mixed',
              'steps': [
                {
                  'id': 'swipe',
                  'name': 'Swipe',
                  'action': 'ui.swipe',
                  'params': <String, Object?>{},
                },
                {
                  'id': 'bad',
                  'name': 'Bad',
                  'action': 'ui.tpa',
                  'params': {'key': 'a'},
                },
              ],
            },
          ],
        },
      });
      expect(issues.first.isError, isTrue);
      expect(issues.last.isError, isFalse);
    });

    test('formats as path, flow.step, message and rule', () {
      final issue = _lint(_flow('ui.tpa')).single;
      expect(
        issue.format(),
        'catalog.json › demo.one: Unknown action "ui.tpa". Use a ui.* action '
        'or an app.* handler you registered. [unknown-action]',
      );
    });
  });
}
