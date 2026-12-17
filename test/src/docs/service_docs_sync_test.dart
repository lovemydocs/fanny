@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every `ext.fanny.<name>` a document mentions.
Set<String> _mentioned(String markdown) => RegExp(
  r'ext\.fanny\.([a-zA-Z]+)',
).allMatches(markdown).map((m) => m.group(1)!).toSet();

/// Every bundled skill, by folder name.
Map<String, String> _skills() {
  final out = <String, String>{};
  for (final entity in Directory('skills').listSync()) {
    if (entity is! Directory) continue;
    final file = File('${entity.path}/SKILL.md');
    if (file.existsSync()) {
      out[entity.path.split(Platform.pathSeparator).last] = file
          .readAsStringSync();
    }
  }
  return out;
}

/// The `key: value` lines of a SKILL.md's YAML frontmatter.
Map<String, String> _frontmatter(String markdown) {
  final lines = markdown.split('\n');
  if (lines.isEmpty || lines.first.trim() != '---') return const {};
  final out = <String, String>{};
  for (final line in lines.skip(1)) {
    if (line.trim() == '---') break;
    final colon = line.indexOf(':');
    if (colon > 0) {
      out[line.substring(0, colon).trim()] = line.substring(colon + 1).trim();
    }
  }
  return out;
}

void main() {
  final readme = File('README.md').readAsStringSync();
  // The method table lives here; the README links to it.
  final page = File('doc/service-extensions.md');
  final skills = _skills();
  final skill = skills.values.join('\n');

  group('the service surface the docs promise', () {
    test('the page the README links to exists', () {
      expect(page.existsSync(), isTrue, reason: 'run from the package root');
      expect(
        readme,
        contains('doc/service-extensions.md'),
        reason: 'a method table nobody links to is one nobody wires against',
      );
    });

    test('the page names only methods that exist', () {
      expect(_mentioned(page.readAsStringSync()), isNotEmpty);
      expect(
        _mentioned(page.readAsStringSync()).difference(
          FannyService.methods.toSet(),
        ),
        isEmpty,
        reason:
            'That table is what people wire against. A method renamed in '
            'FannyService has to be renamed here too.',
      );
    });

    test('the page names every method', () {
      expect(
        FannyService.methods.toSet().difference(
          _mentioned(page.readAsStringSync()),
        ),
        isEmpty,
        reason: 'A new method nobody documents is a method nobody calls.',
      );
    });

    test('every skill tells the agent to call methods that exist', () {
      expect(_mentioned(skill), isNotEmpty);
      for (final entry in skills.entries) {
        expect(
          _mentioned(entry.value).difference(FannyService.methods.toSet()),
          isEmpty,
          reason:
              'A skill is instructions an agent follows literally, so a call '
              'that does not exist is a failed turn, not a warning. '
              '${entry.key} names one.',
        );
      }
    });
  });

  group('the skills this package ships', () {
    test('there is at least one, and fanny-flow is among them', () {
      expect(skills.keys, contains('fanny-flow'));
    });

    test('each folder is named the way the skills CLI requires', () {
      // `dart run skills@ get` only installs a skill whose folder starts with
      // the package name and a hyphen, so a folder named "setup" ships but is
      // never installed by it.
      for (final name in skills.keys) {
        expect(
          name.startsWith('fanny-'),
          isTrue,
          reason: 'skills/$name would be skipped by the skills CLI',
        );
      }
    });

    test('each declares a name that matches its folder, and a description', () {
      for (final entry in skills.entries) {
        final front = _frontmatter(entry.value);

        expect(
          front['name'],
          entry.key,
          reason: 'skills/${entry.key} declares a different name',
        );
        expect(
          front['description'] ?? '',
          isNotEmpty,
          reason:
              'The description is what an agent matches on to pick the skill; '
              '${entry.key} has none on one line.',
        );
      }
    });
  });

  group('the commands the docs tell people to run', () {
    test('exist in bin/', () {
      final docs = Directory('doc')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.md'))
          .map((f) => f.readAsStringSync())
          .join('\n');
      final commands = RegExp(
        r'dart run fanny:([a-z_]+)',
      ).allMatches('$readme$skill$docs').map((m) => m.group(1)!).toSet();

      expect(commands, contains('fanny_context'));
      expect(commands, contains('fanny_lint'));
      for (final command in commands) {
        expect(
          File('bin/$command.dart').existsSync(),
          isTrue,
          reason: 'bin/$command.dart is documented but missing',
        );
      }
    });
  });
}
