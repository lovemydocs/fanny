// Checks Fanny flow catalogs without running the app.
//
//   dart run fanny:fanny_lint [dir] [--app-actions app.a,app.b]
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
      'Usage: dart run fanny:fanny_lint [dir] [--app-actions a,b]\n\n'
      '  dir           catalog directory (default: $_defaultDir)\n'
      '  --app-actions comma-separated app.* handlers the host registers.\n'
      '                Given, any other app.* is reported; omitted, every\n'
      '                app.* is accepted.',
    );
    return 0;
  }

  var dirPath = _defaultDir;
  final appActions = <String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--app-actions') {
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
    stderr.writeln(
      'No catalog directory at "$dirPath". Pass one as the first argument.',
    );
    return 2;
  }

  final files =
      dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  if (files.isEmpty) {
    stderr.writeln('No .json catalog in "$dirPath".');
    return 2;
  }

  final catalogs = <String, Object?>{};
  var unreadable = 0;
  for (final file in files) {
    try {
      catalogs[file.path] = jsonDecode(file.readAsStringSync());
    } on FormatException catch (e) {
      unreadable++;
      stdout.writeln('error  ${file.path}: invalid JSON: ${e.message}');
    }
  }

  final issues = FlowCatalogLint.run(catalogs, hostActions: appActions);
  for (final issue in issues) {
    final tag = issue.isError ? 'error ' : 'warn  ';
    stdout.writeln('$tag ${issue.format()}');
  }

  final pubspecWarnings = _pubspecAssetWarnings(dirPath);
  for (final warning in pubspecWarnings) {
    stdout.writeln('warn   $warning');
  }

  final errors = issues.where((i) => i.isError).length + unreadable;
  final warnings =
      issues.where((i) => !i.isError).length + pubspecWarnings.length;
  stdout.writeln(
    '\n${files.length} catalog(s) checked: $errors error(s), '
    '$warnings warning(s).',
  );
  return errors > 0 ? 1 : 0;
}

/// Best-effort check that [dirPath] is declared under `flutter: assets:`.
///
/// Line-based rather than a real YAML parse, to keep the package
/// dependency-free. Returns nothing when there is no pubspec to read.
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
