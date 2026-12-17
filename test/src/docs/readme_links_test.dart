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

void main() {
  final docs = [
    File('README.md'),
    ...Directory('doc')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.md')),
  ];

  group('every relative link the docs carry', () {
    test('points at a file or folder that exists', () {
      expect(docs.length, greaterThan(1), reason: 'run from the package root');

      final broken = <String>[];
      for (final doc in docs) {
        for (var target in _targets(doc.readAsStringSync())) {
          // The HTML header needs absolute URLs for pub.dev, so check those
          // back against the repository instead of skipping them.
          const blob = 'https://github.com/lovemydocs/fanny/blob/main/';
          if (target.startsWith(blob)) {
            target = target.substring(blob.length);
          } else if (target.startsWith('http') ||
              target.startsWith('mailto:') ||
              target.startsWith('#')) {
            continue;
          }
          final path = target.split('#').first;
          if (path.isEmpty) continue;
          final resolved = _resolve(doc, path);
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

    test('points at a heading that exists, when it names one', () {
      final broken = <String>[];
      for (final doc in docs) {
        final body = doc.readAsStringSync();
        for (final target in _targets(body)) {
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
