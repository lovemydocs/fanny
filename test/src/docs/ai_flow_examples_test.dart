@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fenced ```json blocks in [markdown].
List<String> _jsonBlocks(String markdown) => RegExp(
  r'```json\n(.*?)\n```',
  dotAll: true,
).allMatches(markdown).map((m) => m.group(1)!).toList();

void main() {
  group('doc/ai-flow-examples.md', () {
    final doc = File('doc/ai-flow-examples.md');

    test('exists and is linked from the README', () {
      expect(doc.existsSync(), isTrue, reason: 'run from the package root');
      expect(
        File('README.md').readAsStringSync(),
        contains('doc/ai-flow-examples.md'),
        reason: 'an examples doc nobody links to is a doc nobody reads',
      );
    });

    test('every catalog it shows passes the linter', () {
      final blocks = _jsonBlocks(doc.readAsStringSync());
      expect(blocks, isNotEmpty);

      // Resolve ui.runFlow against the fragments the example app ships, the
      // way a reader following the doc would.
      final knownFlowIds = <String>{};
      for (final file in Directory(
        'example/assets/dev_flows',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map && decoded['flows'] is List) {
          for (final flow in decoded['flows'] as List) {
            if (flow is Map && flow['id'] is String) {
              knownFlowIds.add(flow['id'] as String);
            }
          }
        }
      }

      var checked = 0;
      for (var i = 0; i < blocks.length; i++) {
        Object? decoded;
        try {
          decoded = jsonDecode(blocks[i]);
        } on FormatException {
          // Step fragments are shown without their enclosing catalog.
          continue;
        }
        if (decoded is! Map || decoded['flows'] is! List) continue;

        checked++;
        final issues = FlowCatalogLint.run({
          'doc block $i': decoded,
        }, knownFlowIds: knownFlowIds);
        expect(
          issues.map((issue) => issue.format()).toList(),
          isEmpty,
          reason: 'the doc teaches this catalog, so it has to be a good one',
        );
      }

      expect(
        checked,
        greaterThan(0),
        reason: 'no complete catalog left in the doc to check',
      );
    });
  });
}
