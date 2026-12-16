@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../tool/sync_flow_prompt.dart';

/// The fenced block under a `### <heading>` section of a markdown file.
String _fencedBlockUnder(String markdown, String heading) {
  final start = markdown.indexOf('### $heading');
  expect(start, greaterThan(-1), reason: 'no "### $heading" section');
  final fenceOpen = markdown.indexOf('````text', start);
  expect(fenceOpen, greaterThan(-1), reason: 'no fenced block under $heading');
  final fenceClose = markdown.indexOf('\n````', fenceOpen + 8);
  expect(fenceClose, greaterThan(-1), reason: 'unclosed block under $heading');
  return markdown.substring(fenceOpen, fenceClose + '\n````'.length).trim();
}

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

    test('is embedded in the README unchanged', () {
      final template = blockFrom(source.readAsStringSync(), 'template');
      final inReadme = _fencedBlockUnder(readme.readAsStringSync(), 'Prompt');
      expect(
        inReadme,
        template,
        reason:
            'The README copy is what people paste from pub.dev. Edit '
            'doc/ai-flow-prompt.md and copy it across, so the two cannot '
            'drift.',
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
