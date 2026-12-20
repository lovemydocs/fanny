import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  tearDown(() => FlowCatalog.replace(const []));

  FlowStep step({
    required String id,
    required String action,
    Map<String, dynamic> params = const {},
    bool alwaysRun = false,
    String? group,
    List<FlowStepRequire> expect = const [],
  }) {
    return FlowStep(
      id: id,
      name: id,
      action: action,
      params: params,
      alwaysRun: alwaysRun,
      group: group,
      expect: expect,
    );
  }

  group('FlowStepExpander', () {
    test('substitutes \$params into child step params', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'child',
          name: 'Child',
          hidden: true,
          steps: [
            step(
              id: 'tap',
              action: 'ui.tap',
              params: {'key': r'$params.localeKey'},
            ),
          ],
        ),
      ]);

      final expanded = FlowStepExpander.expand(
        FlowDefinition(
          id: 'parent',
          name: 'Parent',
          steps: [
            step(
              id: 'run',
              action: 'ui.runFlow',
              params: {'flowId': 'child', 'localeKey': 'it'},
            ),
          ],
        ),
      );

      expect(expanded.steps, hasLength(1));
      expect(expanded.steps.single.id, 'run__tap');
      expect(expanded.steps.single.params['key'], 'it');
      expect(expanded.steps.single.group, 'run');
    });

    test('throws when \$params key is missing', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'child',
          name: 'Child',
          hidden: true,
          steps: [
            step(
              id: 'tap',
              action: 'ui.tap',
              params: {'key': r'$params.localeKey'},
            ),
          ],
        ),
      ]);

      expect(
        () => FlowStepExpander.expand(
          FlowDefinition(
            id: 'parent',
            name: 'Parent',
            steps: [
              step(
                id: 'run',
                action: 'ui.runFlow',
                params: {'flowId': 'child'},
              ),
            ],
          ),
        ),
        throwsA(
          isA<InterpolationException>().having(
            (e) => e.message,
            'message',
            allOf(
              contains(r'$params.localeKey'),
              contains('ui.runFlow "run"'),
            ),
          ),
        ),
      );
    });

    test(r'substitutes $params into the new assertion fields', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'child',
          name: 'Child',
          hidden: true,
          steps: [
            step(
              id: 'check',
              action: 'test.noop',
              params: const {},
              expect: const [
                FlowStepRequire(
                  path: 'status',
                  oneOf: [r'$params.wanted', 'done'],
                  matches: r'^$params.wanted$',
                  notEquals: r'$params.banned',
                ),
              ],
            ),
          ],
        ),
      ]);

      final expanded = FlowStepExpander.expand(
        FlowDefinition(
          id: 'parent',
          name: 'Parent',
          steps: [
            step(
              id: 'run',
              action: 'ui.runFlow',
              params: const {
                'flowId': 'child',
                'wanted': 'open',
                'banned': 'archived',
              },
            ),
          ],
        ),
      );

      final rule = expanded.steps.single.expect.single;
      expect(rule.oneOf, ['open', 'done']);
      expect(rule.matches, r'^open$');
      expect(rule.notEquals, 'archived');
    });

    test('throws on cycle', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'a',
          name: 'A',
          hidden: true,
          steps: [
            step(id: 'to_b', action: 'ui.runFlow', params: {'flowId': 'b'}),
          ],
        ),
        FlowDefinition(
          id: 'b',
          name: 'B',
          hidden: true,
          steps: [
            step(id: 'to_a', action: 'ui.runFlow', params: {'flowId': 'a'}),
          ],
        ),
      ]);

      expect(
        () => FlowStepExpander.expand(FlowCatalog.byId('a')!),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('cycle'),
          ),
        ),
      );
    });

    test('throws when depth exceeds maxDepth', () {
      final flows = <FlowDefinition>[];
      for (var i = 0; i <= FlowStepExpander.maxDepth + 1; i++) {
        final next = i + 1;
        flows.add(
          FlowDefinition(
            id: 'n$i',
            name: 'N$i',
            hidden: true,
            steps: [
              if (i <= FlowStepExpander.maxDepth)
                step(
                  id: 'to_next',
                  action: 'ui.runFlow',
                  params: {'flowId': 'n$next'},
                )
              else
                step(id: 'leaf', action: 'test.noop'),
            ],
          ),
        );
      }
      FlowCatalog.replace(flows);

      expect(
        () => FlowStepExpander.expand(FlowCatalog.byId('n0')!),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('depth exceeded'),
          ),
        ),
      );
    });

    test('preserves alwaysRun and nests group names', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'inner',
          name: 'Inner',
          hidden: true,
          steps: [step(id: 'leaf', action: 'test.noop', alwaysRun: true)],
        ),
        const FlowDefinition(
          id: 'mid',
          name: 'Mid',
          hidden: true,
          steps: [
            FlowStep(
              id: 'wrap',
              name: 'Wrap inner',
              action: 'ui.runFlow',
              params: {'flowId': 'inner'},
            ),
          ],
        ),
      ]);

      final expanded = FlowStepExpander.expand(
        const FlowDefinition(
          id: 'outer',
          name: 'Outer',
          steps: [
            FlowStep(
              id: 'call',
              name: 'Call mid',
              action: 'ui.runFlow',
              params: {'flowId': 'mid'},
            ),
          ],
        ),
      );

      expect(expanded.steps, hasLength(1));
      expect(expanded.steps.single.alwaysRun, isTrue);
      expect(expanded.steps.single.group, 'Call mid / Wrap inner');
      expect(expanded.steps.single.id, 'call__wrap__leaf');
    });

    test('assigns parent runFlow name as group', () {
      FlowCatalog.replace([
        FlowDefinition(
          id: 'child',
          name: 'Child',
          hidden: true,
          steps: [step(id: 'a', action: 'test.noop')],
        ),
      ]);

      final expanded = FlowStepExpander.expand(
        const FlowDefinition(
          id: 'parent',
          name: 'Parent',
          steps: [
            FlowStep(
              id: 'run',
              name: 'Switch to Italian',
              action: 'ui.runFlow',
              params: {'flowId': 'child'},
            ),
          ],
        ),
      );

      expect(expanded.steps.single.group, 'Switch to Italian');
    });
  });
}
