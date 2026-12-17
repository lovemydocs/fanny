// Reads the finders, types, handlers and fragments a flow needs out of an app.
//
//   dart run fanny:fanny_context [dir] [--feature path] [--catalog dir] [--json]
//
// The README prompt asks a person to paste these by hand from the device.
// This reads them from the source, and says which keys are usable as finders
// and which only exist at run time.
//
// Imports only Flutter-free parts of the package, so this runs under the
// plain Dart VM inside any Flutter app.
import 'dart:convert';
import 'dart:io';

import 'package:fanny/src/engine/fanny_context_scan.dart';

const _defaultDir = 'lib';
const _defaultCatalog = 'assets/dev_flows';

const _usage = '''
Usage: dart run fanny:fanny_context [dir] [options]

  dir          source directory to scan (default: $_defaultDir)
  --feature    read finders from this subdirectory only; types, handlers and
               fragments still come from dir
  --catalog    flow catalog directory (default: $_defaultCatalog)
  --json       machine-readable output, for a tool rather than a chat
''';

/// Dart sources under [dir], skipping generated files and build output.
Map<String, String> _readDart(Directory dir) {
  final out = <String, String>{};
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File) continue;
    final path = entity.path;
    if (!path.endsWith('.dart')) continue;
    if (path.endsWith('.g.dart') ||
        path.endsWith('.freezed.dart') ||
        path.endsWith('.gen.dart') ||
        path.contains('/.dart_tool/') ||
        path.contains('/build/')) {
      continue;
    }
    try {
      out[path] = entity.readAsStringSync();
    } on FileSystemException {
      // Unreadable file: nothing to harvest, nothing to report.
    }
  }
  return out;
}

Map<String, String> _readCatalogs(Directory dir) {
  if (!dir.existsSync()) return const {};
  final out = <String, String>{};
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.json')) continue;
    try {
      out[entity.path] = entity.readAsStringSync();
    } on FileSystemException {
      // Same.
    }
  }
  return out;
}

int _run(List<String> args) {
  if (args.contains('-h') || args.contains('--help')) {
    stdout.write(_usage);
    return 0;
  }

  var dirPath = _defaultDir;
  var catalogPath = _defaultCatalog;
  String? featurePath;
  var asJson = false;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    String? value(String name) {
      if (arg == name) {
        if (i + 1 >= args.length) return null;
        return args[++i];
      }
      if (arg.startsWith('$name=')) return arg.substring(name.length + 1);
      return null;
    }

    if (arg == '--json') {
      asJson = true;
    } else if (arg == '--feature' || arg.startsWith('--feature=')) {
      final given = value('--feature');
      if (given == null) {
        stderr.writeln('--feature needs a path.');
        return 2;
      }
      featurePath = given;
    } else if (arg == '--catalog' || arg.startsWith('--catalog=')) {
      final given = value('--catalog');
      if (given == null) {
        stderr.writeln('--catalog needs a path.');
        return 2;
      }
      catalogPath = given;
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
      'No source directory at "$dirPath". Pass one as the first argument.',
    );
    return 2;
  }

  final sources = _readDart(dir);
  if (sources.isEmpty) {
    stderr.writeln('No Dart files under "$dirPath".');
    return 2;
  }

  Map<String, String>? keySources;
  if (featurePath != null) {
    final feature = Directory(featurePath);
    if (!feature.existsSync()) {
      stderr.writeln('No directory at "$featurePath".');
      return 2;
    }
    keySources = _readDart(feature);
    if (keySources.isEmpty) {
      stderr.writeln('No Dart files under "$featurePath".');
      return 2;
    }
  }

  final context = FannyContextScan.run(
    sources: sources,
    keySources: keySources,
    catalogs: _readCatalogs(Directory(catalogPath)),
  );

  if (asJson) {
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(context.toJson()));
    return 0;
  }

  final usable = context.ofKind(FannyKeyKind.usable).length;
  final runtime = context.ofKind(FannyKeyKind.runtime).length;
  final indirect = context.ofKind(FannyKeyKind.indirect).length;
  stdout
    ..writeln(
      '# Fanny context — ${context.filesScanned} file(s): '
      '$usable usable key(s), $indirect indirect, $runtime run-time, '
      '${context.widgetTypes.length} type(s), '
      '${context.handlers.length} handler(s), '
      '${context.fragments.length} fragment(s)',
    )
    ..writeln(
      '# Paste below the Journey in the Fanny prompt. A key built from '
      'run-time data is listed but commented out: it is not a finder.',
    )
    ..writeln()
    ..write(context.toPromptBlock());

  if (usable == 0) {
    stdout.writeln(
      '\n# No usable ValueKey found. Either the screen is not keyed yet — '
      'add one where you are automating — or the finders are text and '
      'semantics labels, which only a running app can show you '
      '(Copy screen outline, or ext.fanny.outline).',
    );
  }
  return 0;
}

void main(List<String> args) {
  exitCode = _run(args);
}
