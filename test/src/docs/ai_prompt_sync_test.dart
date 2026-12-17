@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../tool/sync_flow_prompt.dart';

void main() {
  final source = File('doc/ai-flow-prompt.md');
  final readme = File('README.md');
  final mirror = File('skills/fanny-flow/reference/flow-rules.md');

  group('the AI flow prompt', () {
    test('lists exactly the actions Fanny registers', () {
      final template = blockFrom(source.readAsStringSync(), 'template');
      expect(template, isNotNull, reason: 'no begin/end template markers');

      final mentioned = RegExp(
        r'ui\.[A-Za-z]+',
      ).allMatches(template!).map((m) => m.group(0)!).toSet();

      expect(
        mentioned,
        {...fannyUiActions, fannyRunFlowAction},
        reason:
            'The prompt tells a model which actions exist. When '
            'registerFannyUiHandlers changes, doc/ai-flow-prompt.md has to '
            'change with it, or every model writes a flow against the old '
            'list.',
      );
    });

    test('is the page the README sends people to', () {
      expect(
        readme.readAsStringSync(),
        contains('doc/ai-flow-prompt.md'),
        reason:
            'The README no longer embeds the prompt, so the link to this '
            'file is the only way anybody reaches it from pub.dev.',
      );
    });

    test('matches the generated copy the skill ships', () {
      expect(mirror.existsSync(), isTrue, reason: '${mirror.path} is missing');
      expect(
        mirror.readAsStringSync(),
        renderMirror(source.readAsStringSync()),
        reason:
            'The skill travels on its own into another repository, so it '
            'carries its own copy. Regenerate it: '
            'dart run tool/sync_flow_prompt.dart',
      );
    });
  });
}
