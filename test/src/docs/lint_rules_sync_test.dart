@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rule ids a markdown table documents, as `| \`rule-id\` | severity |`.
Map<String, String> _documented(String markdown) {
  final out = <String, String>{};
  for (final row in RegExp(
    r'^\|\s*`([a-z]+(?:-[a-z]+)+)`\s*\|\s*(error|warning)\s*\|',
    multiLine: true,
  ).allMatches(markdown)) {
    out[row.group(1)!] = row.group(2)!;
  }
  return out;
}

/// Every rule id a Dart source reports, however it builds the issue:
/// `rule: 'x'`, or the `add('x', …)` / `err('x', …)` helpers.
Set<String> _reported(File source) {
  final code = source.readAsStringSync();
  return {
    ...RegExp(
      r"rule:\s*'([a-z]+(?:-[a-z]+)+)'",
    ).allMatches(code).map((m) => m.group(1)!),
    ...RegExp(
      r"\b(?:add|err)\(\s*'([a-z]+(?:-[a-z]+)+)'",
    ).allMatches(code).map((m) => m.group(1)!),
  };
}

void main() {
  final page = File('doc/reference.md');
  final lint = File('lib/src/engine/flow_catalog_lint.dart');
  final cli = File('bin/fanny_lint.dart');

  group('the lint rules the reference documents', () {
    test('are exactly the ones FlowCatalogLint publishes', () {
      expect(page.existsSync(), isTrue, reason: 'run from the package root');
      final documented = _documented(page.readAsStringSync());

      expect(
        FlowCatalogLint.rules.keys.toSet().difference(documented.keys.toSet()),
        isEmpty,
        reason:
            'A rule nobody documents is a failure nobody can look up. Add it '
            'to the Lint rules table in doc/reference.md.',
      );
      expect(
        documented.keys.toSet().difference({
          ...FlowCatalogLint.rules.keys,
          ..._reported(cli),
        }),
        isEmpty,
        reason:
            'The table promises a rule that neither the linter nor the CLI '
            'can report.',
      );
    });

    test('carry the severity the linter reports them at', () {
      final documented = _documented(page.readAsStringSync());
      for (final entry in FlowCatalogLint.rules.entries) {
        expect(
          documented[entry.key],
          entry.value.name,
          reason:
              'Only an error makes fanny_lint exit non-zero, so the severity '
              'in the table is what a reader plans their CI around. '
              '${entry.key} disagrees with FlowCatalogLint.rules.',
        );
      }
    });

    test('cover every rule the linter actually reports', () {
      // Guards the map itself: a rule added to the code but not to
      // FlowCatalogLint.rules would otherwise pass the tests above.
      expect(
        _reported(lint).difference(FlowCatalogLint.rules.keys.toSet()),
        isEmpty,
        reason:
            'flow_catalog_lint.dart reports a rule that '
            'FlowCatalogLint.rules does not list.',
      );
      expect(
        _reported(lint),
        isNotEmpty,
        reason: 'the regex found no rule at all — it has gone stale',
      );
    });

    test('cover the two the command adds on top', () {
      final documented = _documented(page.readAsStringSync());
      final fromCli = _reported(cli).difference(
        FlowCatalogLint.rules.keys.toSet(),
      );
      expect(fromCli, isNotEmpty, reason: 'the CLI used to add its own rules');
      for (final rule in fromCli) {
        expect(
          documented.keys,
          contains(rule),
          reason:
              '$rule only ever comes from bin/fanny_lint.dart, so the '
              'reference is the only place it is written down.',
        );
      }
    });
  });
}
