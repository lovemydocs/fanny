@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The version in `pubspec.yaml` is the one pub.dev publishes, so everything
/// else that names a version has to agree with it.
///
/// Cutting a release means editing that number in four places. Nothing used
/// to check that all four moved, and a stale one is invisible in review: the
/// README would tell people to depend on a version that is not the latest,
/// and the banner would be served from the previous release's cache entry.
String _pubspecVersion() {
  final match = RegExp(
    r'^version:\s*(\S+)',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());

  expect(match, isNotNull, reason: 'pubspec.yaml declares no version');
  return match!.group(1)!;
}

void main() {
  late String version;
  late String readme;

  setUpAll(() {
    expect(
      File('pubspec.yaml').existsSync(),
      isTrue,
      reason: 'run from the package root',
    );
    version = _pubspecVersion();
    readme = File('README.md').readAsStringSync();
  });

  group('every version the docs name', () {
    test('the README tells people to depend on the published one', () {
      expect(
        readme,
        contains('fanny: ^$version'),
        reason: 'README.md still shows the previous version in Install',
      );
    });

    test('the setup skill agrees with the README', () {
      expect(
        File('skills/fanny-setup/SKILL.md').readAsStringSync(),
        contains('fanny: ^$version'),
        reason: 'skills/fanny-setup/SKILL.md was missed by the bump',
      );
    });

    test('the README cache-bust params are all this release', () {
      // GitHub serves raw images with a long cache. The ?v= param is what
      // makes a new banner show up, so one left behind silently serves the
      // old image.
      final found = RegExp(
        r'\?v=([0-9]+\.[0-9]+\.[0-9]+)',
      ).allMatches(readme).map((m) => m.group(1)!).toSet();

      expect(
        found,
        isNotEmpty,
        reason: 'no ?v= param found — did the image URLs change shape?',
      );
      expect(found, {version});
    });

    test('the CHANGELOG has an entry for it', () {
      // Not necessarily the first heading: this passes whether or not an
      // `## Unreleased` section is in use, while still catching a pubspec
      // bumped with nothing written about it.
      expect(
        File('CHANGELOG.md').readAsStringSync(),
        matches(RegExp('^## ${RegExp.escape(version)}\$', multiLine: true)),
        reason: 'CHANGELOG.md has no "## $version" heading',
      );
    });
  });
}
