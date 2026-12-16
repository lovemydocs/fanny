// Installs the bundled Claude Code skill into a project.
//
//   dart run fanny:fanny_skill --install [--dir .claude/skills] [--force]
//
// Finds its own package in the pub cache rather than asking the person to
// guess where that is, so the install is one command with no paths in it.
import 'dart:io';
import 'dart:isolate';

const _skill = 'fanny-flow';
const _defaultDir = '.claude/skills';

/// Directory of the installed `fanny` package.
Future<Directory?> _packageRoot() async {
  final lib = await Isolate.resolvePackageUri(
    Uri.parse('package:fanny/fanny.dart'),
  );
  if (lib == null) return null;
  return Directory.fromUri(lib.resolve('.')).parent;
}

int _copyInto(Directory from, Directory to, {required bool force}) {
  var written = 0;
  for (final entity in from.listSync(recursive: true)) {
    final relative = entity.path.substring(from.path.length + 1);
    if (entity is Directory) {
      Directory('${to.path}/$relative').createSync(recursive: true);
      continue;
    }
    if (entity is! File) continue;
    final target = File('${to.path}/$relative');
    if (target.existsSync() && !force) {
      stdout.writeln('  kept    $relative (already there; --force replaces)');
      continue;
    }
    target.parent.createSync(recursive: true);
    entity.copySync(target.path);
    stdout.writeln('  wrote   $relative');
    written++;
  }
  return written;
}

Future<int> _run(List<String> args) async {
  final force = args.contains('--force');
  var dirPath = _defaultDir;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--dir' && i + 1 < args.length) dirPath = args[i + 1];
    if (args[i].startsWith('--dir=')) {
      dirPath = args[i].substring('--dir='.length);
    }
  }

  final root = await _packageRoot();
  if (root == null) {
    stderr.writeln('Could not locate the fanny package. Run flutter pub get.');
    return 2;
  }
  final source = Directory('${root.path}/skills/$_skill');
  if (!source.existsSync()) {
    stderr.writeln('This fanny install has no skills/$_skill directory.');
    return 2;
  }

  if (!args.contains('--install')) {
    stdout.writeln(
      'Fanny ships a Claude Code skill that writes flows for this app:\n'
      '  ${source.path}\n\n'
      'It reads your ValueKeys, registered widget types and app.* handlers\n'
      'out of the source, writes the catalog, and checks it with\n'
      'dart run fanny:fanny_lint before handing it back.\n\n'
      'Install it:\n'
      '  dart run fanny:fanny_skill --install\n\n'
      'Then ask Claude Code for a flow in plain words, for example:\n'
      '  "add a Fanny flow that signs in and archives the inbox"',
    );
    return 0;
  }

  final target = Directory('$dirPath/$_skill');
  stdout.writeln('Installing $_skill into ${target.path}');
  target.createSync(recursive: true);
  final written = _copyInto(source, target, force: force);

  stdout.writeln(
    written == 0
        ? '\nNothing to do. Pass --force to replace what is there.'
        : '\n$written file(s) installed. Claude Code picks the skill up in '
              'this project on its next start.',
  );
  return 0;
}

Future<void> main(List<String> args) async {
  exitCode = await _run(args);
}
