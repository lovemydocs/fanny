@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// [target] resolved against the folder holding [from]. Hand-rolled because
/// the docs only ever reach a sibling or the repository root.
String _resolve(File from, String target) {
  final path = from.path.replaceAll(r'\', '/');
  final base = path.contains('/')
      ? path.substring(0, path.lastIndexOf('/'))
      : '.';
  final segments = <String>[];
  for (final segment in '$base/$target'.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      if (segments.isNotEmpty) segments.removeLast();
      continue;
    }
    segments.add(segment);
  }
  return segments.join('/');
}

/// Markdown `](target)` links and HTML `href="target"` targets in [markdown].
Iterable<String> _targets(String markdown) sync* {
  for (final match in RegExp(r'\]\(([^)\s]+)\)').allMatches(markdown)) {
    yield match.group(1)!;
  }
  for (final match in RegExp(r'href="([^"]+)"').allMatches(markdown)) {
    yield match.group(1)!;
  }
}

/// The repository path an absolute GitHub URL points at, or null.
///
/// README.md and CHANGELOG.md have to use absolute URLs — see the test that
/// says why — so the only way to keep checking those targets is to map them
/// back to the file they name.
String? _repoPath(String target) {
  const prefixes = [
    'https://github.com/lovemydocs/fanny/blob/main/',
    'https://github.com/lovemydocs/fanny/tree/main/',
  ];
  for (final prefix in prefixes) {
    if (target.startsWith(prefix)) return target.substring(prefix.length);
  }
  return null;
}

/// GitHub's heading anchors, closely enough for the links these docs use.
Set<String> _anchors(String markdown) {
  final out = <String>{};
  for (final line in markdown.split('\n')) {
    final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line);
    if (heading == null) continue;
    final slug = heading
        .group(1)!
        .toLowerCase()
        .replaceAll(RegExp(r'[`*_\[\]()./:,·—]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '-');
    out.add(slug);
  }
  return out;
}

/// Every `*.md` under `skills/`, which is shipped and installed elsewhere.
List<File> _skillDocs() {
  return Directory('skills')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.replaceAll(r'\', '/').endsWith('.md'))
      .toList();
}

void main() {
  final skillDocs = _skillDocs();
  final docs = [
    File('README.md'),
    ...Directory(
      'doc',
    ).listSync().whereType<File>().where((f) => f.path.endsWith('.md')),
    ...skillDocs,
  ];

  group('every relative link the docs carry', () {
    test('points at a file or folder that exists', () {
      expect(docs.length, greaterThan(1), reason: 'run from the package root');

      final broken = <String>[];
      for (final doc in docs) {
        for (var target in _targets(doc.readAsStringSync())) {
          // An absolute URL into this repository names a file like any
          // other link, so check it instead of skipping it.
          // An absolute URL names a path from the repository root, not from
          // the folder the link sits in — which only looked the same while
          // every file carrying one lived at the root.
          var fromRoot = false;
          final inRepo = _repoPath(target);
          if (inRepo != null) {
            target = inRepo;
            fromRoot = true;
          } else if (target.startsWith('http') ||
              target.startsWith('mailto:') ||
              target.startsWith('#')) {
            continue;
          }
          final path = target.split('#').first;
          if (path.isEmpty) continue;
          final resolved = fromRoot ? path : _resolve(doc, path);
          if (!File(resolved).existsSync() &&
              !Directory(resolved).existsSync()) {
            broken.add('${doc.path} -> $target');
          }
        }
      }

      expect(
        broken,
        isEmpty,
        reason:
            'The README is a landing page that sends people into doc/, so a '
            'link that moved without its target is the one bug a reader '
            'cannot work around.',
      );
    });

    // A skill is installed into somebody else's project, where this
    // repository is not on disk: `../doc/reports.md` resolves to nothing, and
    // the agent reading it has no way to know what it was supposed to say.
    // Inside its own folder is the one relative link that survives the trip.
    test('leaves a skill folder only by absolute URL', () {
      expect(skillDocs, isNotEmpty, reason: 'run from the package root');

      final escaping = <String>[];
      for (final doc in skillDocs) {
        final path = doc.path.replaceAll(r'\', '/');
        final home = path.split('/').take(2).join('/');
        for (final target in _targets(doc.readAsStringSync())) {
          if (_repoPath(target) != null ||
              target.startsWith('http') ||
              target.startsWith('mailto:') ||
              target.startsWith('#')) {
            continue;
          }
          final file = target.split('#').first;
          if (file.isEmpty) continue;
          if (!_resolve(doc, file).startsWith('$home/')) {
            escaping.add('${doc.path} -> $target');
          }
        }
      }

      expect(
        escaping,
        isEmpty,
        reason:
            'Link it as https://github.com/lovemydocs/fanny/blob/main/<path>, '
            'which works from an installed skill as well as from here.',
      );
    });

    test('is absolute in the two files pub.dev renders', () {
      // pub.dev drops a relative markdown link rather than resolving it, so
      // on the package page the text stays and the link is simply gone — the
      // Documentation table read as a list of plain words until 1.3.0. The
      // repository field makes no difference; the links have to be absolute.
      // The other test checks they still point at something real.
      final flat = <String>[];
      for (final doc in [File('README.md'), File('CHANGELOG.md')]) {
        for (final target in _targets(doc.readAsStringSync())) {
          if (target.startsWith('http') ||
              target.startsWith('mailto:') ||
              target.startsWith('#')) {
            continue;
          }
          flat.add('${doc.path} -> $target');
        }
      }

      expect(
        flat,
        isEmpty,
        reason:
            'Write it as https://github.com/lovemydocs/fanny/blob/main/<path> '
            '(tree/main for a folder). A fragment-only link is fine: pub.dev '
            'keeps those.',
      );
    });

    test('points at a heading that exists, when it names one', () {
      final broken = <String>[];
      for (final doc in docs) {
        final body = doc.readAsStringSync();
        for (var target in _targets(body)) {
          target = _repoPath(target) ?? target;
          if (target.startsWith('http') || target.startsWith('mailto:')) {
            continue;
          }
          if (!target.contains('#')) continue;
          final parts = target.split('#');
          final anchor = parts.last;
          if (anchor.isEmpty) continue;
          // `file.dart#L42` is a GitHub line link, not a heading.
          if (!parts.first.endsWith('.md') && parts.first.isNotEmpty) continue;

          final file = parts.first.isEmpty
              ? doc
              : File(_resolve(doc, parts.first));
          if (!file.existsSync()) continue; // the other test reports this
          if (!_anchors(file.readAsStringSync()).contains(anchor)) {
            broken.add('${doc.path} -> $target');
          }
        }
      }

      expect(broken, isEmpty, reason: 'an anchor no heading answers to');
    });
  });
}
