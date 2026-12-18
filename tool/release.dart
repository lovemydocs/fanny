// Moves the version to a new release, in every file that names it.
//
//   dart run tool/release.dart 1.6.0     # apply, then run the checks
//   dart run tool/release.dart --check   # verify the files agree, change nothing
//   dart run tool/release.dart 1.6.0 --skip-checks
//
// Deliberately narrow. It edits files and runs `flutter analyze` and
// `flutter test`; it does not touch git, and it never tags or publishes — a
// tag push starts the real publish to pub.dev, and that cannot be undone, so
// it stays a human step. It does not write the changelog either: the entries
// are written by hand, and this only renames the `## Unreleased` heading.
//
// `test/src/docs/version_sync_test.dart` checks the same files from CI, so a
// release that skipped one cannot reach main either way. This is the shorter
// road, not the safety net.
import 'dart:io';

/// Every file that names the release, and how it names it.
///
/// [pattern] has to match the current version somewhere in the file, with the
/// version itself as group 1, so a reshaped file fails loudly instead of
/// being skipped in silence.
class VersionSite {
  const VersionSite({
    required this.path,
    required this.pattern,
    required this.render,
    required this.what,
    this.occurrences = 1,
  });

  final String path;
  final RegExp pattern;

  /// The text this site should carry for [version].
  final String Function(String version) render;

  /// What a reader loses when this one is stale.
  final String what;

  /// How many times the pattern is expected to appear. `-1` means one or more.
  final int occurrences;

  File get file => File(path);
}

final _sites = <VersionSite>[
  VersionSite(
    path: 'pubspec.yaml',
    pattern: RegExp(r'^version:\s*(\S+)', multiLine: true),
    render: (v) => 'version: $v',
    what: 'the version pub.dev publishes',
  ),
  VersionSite(
    path: 'README.md',
    pattern: RegExp(r'fanny:\s*\^(\S+)'),
    render: (v) => 'fanny: ^$v',
    what: 'the version the install snippet tells people to depend on',
  ),
  VersionSite(
    path: 'README.md',
    pattern: RegExp(r'\?v=([0-9]+\.[0-9]+\.[0-9]+)'),
    render: (v) => '?v=$v',
    what: 'the image cache-busters — a stale one serves the old banner',
    occurrences: -1,
  ),
  VersionSite(
    path: 'skills/fanny-setup/SKILL.md',
    pattern: RegExp(r'fanny:\s*\^(\S+)'),
    render: (v) => 'fanny: ^$v',
    what: 'the version the setup skill wires into a host app',
  ),
  VersionSite(
    path: 'lib/src/ui/flow_cucumber_report.dart',
    pattern: RegExp(r"fannyVersion = '([^']+)'"),
    render: (v) => "fannyVersion = '$v'",
    what: 'the version every exported Cucumber report is signed with',
  ),
];

const _changelog = 'CHANGELOG.md';
const _unreleased = '## Unreleased';

String _pubspecVersion() {
  final match = RegExp(
    r'^version:\s*(\S+)',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());
  if (match == null) _bail('pubspec.yaml declares no version');
  return match.group(1)!;
}

Never _bail(String message) {
  stderr.writeln('release: $message');
  exit(1);
}

void _requirePackageRoot() {
  if (!File('pubspec.yaml').existsSync()) {
    _bail('run this from the package root');
  }
}

/// The versions [site] currently carries.
List<String> _found(VersionSite site) {
  if (!site.file.existsSync()) _bail('${site.path} is missing');
  return site.pattern
      .allMatches(site.file.readAsStringSync())
      .map((m) => m.group(1)!)
      .toList();
}

/// Reports every site that disagrees with [version]. Changes nothing.
int _check(String version) {
  final problems = <String>[];
  for (final site in _sites) {
    final found = _found(site);
    if (found.isEmpty) {
      problems.add('${site.path}: nothing matches ${site.pattern.pattern}');
      continue;
    }
    for (final value in found.toSet()) {
      if (value != version) {
        problems.add(
          '${site.path}: says $value, pubspec says $version '
          '(${site.what})',
        );
      }
    }
  }

  final changelog = File(_changelog).readAsStringSync();
  if (!RegExp(
    '^## ${RegExp.escape(version)}\$',
    multiLine: true,
  ).hasMatch(changelog)) {
    problems.add('$_changelog: no "## $version" heading');
  }

  if (problems.isEmpty) {
    stdout.writeln('release: every file says $version');
    return 0;
  }
  stdout.writeln('release: ${problems.length} file(s) out of step\n');
  for (final problem in problems) {
    stdout.writeln('  - $problem');
  }
  return 1;
}

/// Refuses the release before a single file is written.
///
/// Found by using it: the changelog check used to run after the five version
/// sites were already rewritten, so a release with nothing written about it
/// left the tree half-edited and a `git checkout` to undo.
void _preflight(String version) {
  final problems = <String>[];
  for (final site in _sites) {
    final found = site.pattern.allMatches(site.file.readAsStringSync()).length;
    if (found == 0) {
      problems.add(
        '${site.path}: nothing matches ${site.pattern.pattern}. The file '
        'changed shape, so this release would leave ${site.what} behind.',
      );
    } else if (site.occurrences != -1 && found != site.occurrences) {
      problems.add(
        '${site.path}: expected ${site.occurrences} match(es), found $found.',
      );
    }
  }

  final body = File(_changelog).readAsStringSync();
  final hasHeading = RegExp(
    '^## ${RegExp.escape(version)}\$',
    multiLine: true,
  ).hasMatch(body);
  if (!hasHeading && !body.contains(_unreleased)) {
    problems.add(
      '$_changelog has neither "$_unreleased" nor "## $version". Write the '
      'entries for this release first — this script does not invent them.',
    );
  }

  if (problems.isEmpty) return;
  stderr.writeln('release: not starting, ${problems.length} problem(s)\n');
  for (final problem in problems) {
    stderr.writeln('  - $problem');
  }
  exit(1);
}

/// Rewrites [site] to [version], and says what it did.
void _apply(VersionSite site, String version) {
  final before = site.file.readAsStringSync();
  final found = site.pattern.allMatches(before).toList();
  final after = before.replaceAllMapped(
    site.pattern,
    (_) => site.render(version),
  );
  if (after == before) {
    stdout.writeln('  = ${site.path} already says $version');
    return;
  }
  site.file.writeAsStringSync(after);
  stdout.writeln('  ✓ ${site.path} (${found.length} place(s))');
}

/// Turns `## Unreleased` into the release heading.
void _cutChangelog(String version) {
  final file = File(_changelog);
  final body = file.readAsStringSync();
  final heading = '## $version';

  if (RegExp('^${RegExp.escape(heading)}\$', multiLine: true).hasMatch(body)) {
    stdout.writeln('  = $_changelog already has $heading');
    return;
  }
  if (!body.contains(_unreleased)) {
    _bail(
      '$_changelog has neither "$_unreleased" nor "$heading". Write the '
      'entries for this release first — this script does not invent them.',
    );
  }
  file.writeAsStringSync(body.replaceFirst(_unreleased, heading));
  stdout.writeln('  ✓ $_changelog ($_unreleased -> $heading)');
}

/// Runs [command], streaming it, and stops the release if it fails.
void _run(String label, String command, List<String> args) {
  stdout.writeln('\nrelease: $label');
  final result = Process.runSync(command, args);
  final out = '${result.stdout}${result.stderr}'.trim();
  if (result.exitCode != 0) {
    stdout.writeln(out);
    _bail(
      '$label failed — the version is already written, so fix this and '
      'run the command again yourself.',
    );
  }
  final lines = out.split('\n').where((l) => l.trim().isNotEmpty).toList();
  stdout.writeln('  ${lines.isEmpty ? 'ok' : lines.last.trim()}');
}

void main(List<String> args) {
  _requirePackageRoot();

  final flags = args.where((a) => a.startsWith('--')).toSet();
  final positional = args.where((a) => !a.startsWith('--')).toList();
  final unknown = flags.difference({'--check', '--skip-checks'});
  if (unknown.isNotEmpty) _bail('unknown flag(s): ${unknown.join(', ')}');

  if (flags.contains('--check')) {
    if (positional.isNotEmpty) {
      _bail('--check takes no version: it reads the one in pubspec.yaml');
    }
    exit(_check(_pubspecVersion()));
  }

  if (positional.length != 1) {
    _bail('usage: dart run tool/release.dart <version> | --check');
  }
  final version = positional.single;
  if (!RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+([-+].+)?$').hasMatch(version)) {
    _bail('"$version" is not a version like 1.6.0');
  }
  final current = _pubspecVersion();
  if (version == current) {
    _bail(
      'pubspec.yaml already says $current. Use --check to verify the '
      'other files agree.',
    );
  }

  _preflight(version);

  stdout.writeln('release: $current -> $version\n');
  for (final site in _sites) {
    _apply(site, version);
  }
  _cutChangelog(version);

  if (!flags.contains('--skip-checks')) {
    _run('flutter analyze', 'flutter', ['analyze']);
    _run('flutter test', 'flutter', ['test']);
  }

  stdout.writeln('''

release: $version is written. What is left is yours:

  git switch -c release/$version && git add -A
  git commit -m "Release $version"
  dart pub publish --dry-run        # 0 warnings once it is committed
  gh pr create --base main          # merge it after CI passes

Then, and only then, the tag — it starts the publish to pub.dev and cannot be
taken back:

  git tag -a v$version -m "Fanny $version" && git push origin v$version
''');
}
