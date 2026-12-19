// Checks Fanny flow catalogs without running the app.
//
//   dart run fanny:fanny_lint [dir] [--app-actions app.a,app.b] [--json]
//
// Imports only Flutter-free parts of the package, so this runs under the
// plain Dart VM inside any Flutter app.
import 'dart:convert';
import 'dart:io';

import 'package:fanny/src/engine/flow_catalog_lint.dart';

const _defaultDir = 'assets/dev_flows';

Future<int> _run(List<String> args) async {
  if (args.contains('-h') || args.contains('--help')) {
    stdout.writeln(
      'Usage: dart run fanny:fanny_lint [dir] [--served dir] '
      '[--app-actions a,b] [--json]'
      '\n\n'
      '  dir           catalog directory (default: $_defaultDir)\n'
      '  --served      a directory of catalogs you host instead of bundle,\n'
      '                comma-separated or repeated. Linted together with\n'
      '                dir, so a served flow may ui.runFlow a bundled one,\n'
      '                and not expected under flutter: assets:.\n'
      '  --app-actions comma-separated app.* handlers the host registers.\n'
      '                Given, any other app.* is reported; omitted, every\n'
      '                app.* is accepted.\n'
      '  --json        one JSON object on stdout, for a tool rather than a\n'
      '                person. Every outcome is JSON, failures included.',
    );
    return 0;
  }

  var dirPath = _defaultDir;
  final asJson = args.contains('--json');
  final appActions = <String>{};
  // Catalogs the app fetches rather than ships. They belong in the same lint
  // run as the bundled ones — one catalog is what the runner ends up with —
  // but not in the pubspec check, which they will never satisfy.
  final servedPaths = <String>[];
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--json') {
      continue;
    } else if (arg == '--served') {
      if (i + 1 >= args.length) {
        stderr.writeln('--served needs a directory.');
        return 2;
      }
      servedPaths.addAll(
        args[++i].split(',').map((a) => a.trim()).where((a) => a.isNotEmpty),
      );
    } else if (arg.startsWith('--served=')) {
      servedPaths.addAll(
        arg
            .substring('--served='.length)
            .split(',')
            .map((a) => a.trim())
            .where((a) => a.isNotEmpty),
      );
    } else if (arg == '--app-actions') {
      if (i + 1 >= args.length) {
        stderr.writeln('--app-actions needs a value.');
        return 2;
      }
      appActions.addAll(
        args[++i].split(',').map((a) => a.trim()).where((a) => a.isNotEmpty),
      );
    } else if (arg.startsWith('--app-actions=')) {
      appActions.addAll(
        arg
            .substring('--app-actions='.length)
            .split(',')
            .map((a) => a.trim())
            .where((a) => a.isNotEmpty),
      );
    } else if (arg.startsWith('-')) {
      stderr.writeln('Unknown option: $arg');
      return 2;
    } else {
      dirPath = arg;
    }
  }

  final dir = Directory(dirPath);
  if (!dir.existsSync()) {
    return _bail(
      'No catalog directory at "$dirPath". Pass one as the first argument.',
      asJson: asJson,
    );
  }

  final files = _catalogFiles(dir);
  if (files.isEmpty) {
    return _bail('No .json catalog in "$dirPath".', asJson: asJson);
  }

  for (final path in servedPaths) {
    final served = Directory(path);
    if (!served.existsSync()) {
      return _bail('No served catalog directory at "$path".', asJson: asJson);
    }
    final servedFiles = _catalogFiles(served);
    if (servedFiles.isEmpty) {
      return _bail('No .json catalog in "$path".', asJson: asJson);
    }
    files.addAll(servedFiles);
  }

  // A file that will not decode is reported as an issue like any other, so
  // --json hands back one list a caller can walk instead of two channels.
  final catalogs = <String, Object?>{};
  final issues = <FlowLintIssue>[];
  for (final file in files) {
    try {
      catalogs[file.path] = jsonDecode(file.readAsStringSync());
    } on FormatException catch (e) {
      issues.add(
        FlowLintIssue(
          rule: 'invalid-json',
          severity: FlowLintSeverity.error,
          message: 'invalid JSON: ${e.message}',
          path: file.path,
        ),
      );
    }
  }

  issues.addAll(FlowCatalogLint.run(catalogs, hostActions: appActions));
  for (final warning in _pubspecAssetWarnings(dirPath)) {
    issues.add(
      FlowLintIssue(
        rule: 'assets-not-declared',
        severity: FlowLintSeverity.warning,
        message: warning,
        path: 'pubspec.yaml',
      ),
    );
  }

  final errors = issues.where((i) => i.isError).length;
  final warnings = issues.length - errors;

  if (asJson) {
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert({
        'ok': errors == 0,
        'checked': files.length,
        'errors': errors,
        'warnings': warnings,
        'issues': [for (final issue in issues) issue.toJson()],
      }),
    );
    return errors > 0 ? 1 : 0;
  }

  for (final issue in issues) {
    stdout.writeln('${issue.isError ? 'error ' : 'warn  '} ${issue.format()}');
  }
  stdout.writeln(
    '\n${files.length} catalog(s) checked: $errors error(s), '
    '$warnings warning(s).',
  );
  return errors > 0 ? 1 : 0;
}

/// Reports a failure that stopped the lint before it ran, on the channel the
/// caller asked for.
int _bail(String message, {required bool asJson}) {
  if (asJson) {
    stdout.writeln(jsonEncode({'ok': false, 'error': message}));
  } else {
    stderr.writeln(message);
  }
  return 2;
}

/// Best-effort check that [dirPath] is declared under `flutter: assets:`.
///
/// Line-based rather than a real YAML parse, to keep the package
/// dependency-free. Returns nothing when there is no pubspec to read.
List<File> _catalogFiles(Directory dir) {
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

List<String> _pubspecAssetWarnings(String dirPath) {
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync()) return const [];

  final wanted = dirPath.endsWith('/') ? dirPath : '$dirPath/';
  var inAssets = false;
  for (final raw in pubspec.readAsLinesSync()) {
    final line = raw.trim();
    if (line.startsWith('#')) continue;
    if (line == 'assets:') {
      inAssets = true;
      continue;
    }
    if (inAssets) {
      if (!line.startsWith('-')) {
        if (line.isNotEmpty) inAssets = false;
        continue;
      }
      final entry = line
          .substring(1)
          .trim()
          .replaceAll(RegExp(r'^["\x27]|["\x27]$'), '');
      final normalised = entry.endsWith('/') ? entry : '$entry/';
      if (wanted == normalised || wanted.startsWith(normalised)) {
        return const [];
      }
    }
  }
  return [
    'pubspec.yaml does not list "$wanted" under flutter: assets:, so the '
        'runner will not find these catalogs in a build.',
  ];
}

Future<void> main(List<String> args) async {
  exitCode = await _run(args);
}
