@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// The `app.*` handlers `example/lib/main.dart` registers.
Set<String> _exampleHostActions() {
  final main = File('example/lib/main.dart').readAsStringSync();
  return RegExp(
    r"register\(\s*'(app\.[A-Za-z0-9_]+)'",
  ).allMatches(main).map((m) => m.group(1)!).toSet();
}

void main() {
  group('example catalogs', () {
    final dir = Directory('example/assets/dev_flows');

    test('are all readable JSON', () {
      expect(dir.existsSync(), isTrue, reason: 'run from the package root');
      final files = dir.listSync().whereType<File>().where(
        (f) => f.path.endsWith('.json'),
      );
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(
          () => jsonDecode(file.readAsStringSync()),
          returnsNormally,
          reason: file.path,
        );
      }
    });

    test('lint clean against the handlers the example registers', () {
      final hostActions = _exampleHostActions();
      expect(
        hostActions,
        contains('app.resetBoard'),
        reason: 'the harvest regex stopped matching main.dart',
      );

      final catalogs = <String, Object?>{
        for (final file in dir.listSync().whereType<File>().where(
          (f) => f.path.endsWith('.json'),
        ))
          file.path: jsonDecode(file.readAsStringSync()),
      };

      final issues = FlowCatalogLint.run(catalogs, hostActions: hostActions);
      expect(
        issues.map((i) => i.format()).toList(),
        isEmpty,
        reason:
            'The shipped catalogs are the worked examples the README points '
            'at, so they have to pass the linter the README recommends.',
      );
    });
  });
}
