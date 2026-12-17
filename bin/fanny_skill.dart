// Installs the bundled Claude Code skills into a project.
//
//   dart run fanny:fanny_skill --install [--skill fanny-flow]
//                              [--dir .claude/skills] [--force]
//
// Finds its own package in the pub cache rather than asking the person to
// guess where that is, so the install is one command with no paths in it.
import 'dart:io';
import 'dart:isolate';

const _defaultDir = '.claude/skills';

/// The skill folders this package ships, each holding a `SKILL.md`.
///
/// Read off disk rather than listed here, so a skill added to `skills/` is
/// installable without touching this file.
List<Directory> _bundled(Directory skillsRoot) {
  if (!skillsRoot.existsSync()) return const [];
  final found = <Directory>[
    for (final entity in skillsRoot.listSync())
      if (entity is Directory && File('${entity.path}/SKILL.md').existsSync())
        entity,
  ];
  found.sort((a, b) => a.path.compareTo(b.path));
  return found;
}

/// The `# Heading` of a SKILL.md, which says what it is in a few words.
String _title(Directory skill) {
  for (final line in File('${skill.path}/SKILL.md').readAsLinesSync()) {
    if (line.startsWith('# ')) return line.substring(2).trim();
  }
  return '';
}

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
  String? only;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--dir' && i + 1 < args.length) dirPath = args[i + 1];
    if (args[i].startsWith('--dir=')) {
      dirPath = args[i].substring('--dir='.length);
    }
    if (args[i] == '--skill' && i + 1 < args.length) only = args[i + 1];
    if (args[i].startsWith('--skill=')) {
      only = args[i].substring('--skill='.length);
    }
  }

  final root = await _packageRoot();
  if (root == null) {
    stderr.writeln('Could not locate the fanny package. Run flutter pub get.');
    return 2;
  }
  final skillsRoot = Directory('${root.path}/skills');
  var skills = _bundled(skillsRoot);
  if (skills.isEmpty) {
    stderr.writeln('This fanny install has no skills/ directory.');
    return 2;
  }
  if (only != null) {
    skills = skills
        .where((s) => s.path.split(Platform.pathSeparator).last == only)
        .toList();
    if (skills.isEmpty) {
      stderr.writeln(
        'No skill named "$only". This package ships: '
        '${_bundled(skillsRoot).map(_name).join(', ')}.',
      );
      return 2;
    }
  }

  if (!args.contains('--install')) {
    stdout.writeln('Fanny ships ${skills.length} Claude Code skill(s):\n');
    for (final skill in skills) {
      stdout.writeln('  ${_name(skill)}   — ${_title(skill)}');
    }
    stdout.writeln(
      '\nInstall them:\n'
      '  dart run fanny:fanny_skill --install\n\n'
      'One of them:\n'
      '  dart run fanny:fanny_skill --install --skill ${_name(skills.first)}\n\n'
      'Then ask Claude Code in plain words, for example:\n'
      '  "add a Fanny flow that signs in and archives the inbox"',
    );
    return 0;
  }

  var written = 0;
  for (final skill in skills) {
    final target = Directory('$dirPath/${_name(skill)}');
    stdout.writeln('Installing ${_name(skill)} into ${target.path}');
    target.createSync(recursive: true);
    written += _copyInto(skill, target, force: force);
  }

  stdout.writeln(
    written == 0
        ? '\nNothing to do. Pass --force to replace what is there.'
        : '\n$written file(s) installed. Claude Code picks them up in '
              'this project on its next start.',
  );
  return 0;
}

/// The folder name, which is the skill's name.
String _name(Directory skill) => skill.path.split(Platform.pathSeparator).last;

Future<void> main(List<String> args) async {
  exitCode = await _run(args);
}
