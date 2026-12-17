// Regenerates the skill's copy of the flow prompt from doc/ai-flow-prompt.md.
//
//   dart run tool/sync_flow_prompt.dart [--check]
//
// The skill ships on its own into another repository, where doc/ does not
// exist, so it needs its own copy. This keeps that copy mechanical:
// `ai_prompt_sync_test.dart` fails when it drifts.
import 'dart:io';

const _source = 'doc/ai-flow-prompt.md';
const _mirror = 'skills/fanny-flow/reference/flow-rules.md';

/// Text between `<!-- begin:name -->` and `<!-- end:name -->`, trimmed.
String? blockFrom(String markdown, String name) {
  final start = markdown.indexOf('<!-- begin:$name -->');
  final end = markdown.indexOf('<!-- end:$name -->');
  if (start < 0 || end < 0 || end < start) return null;
  return markdown.substring(start + '<!-- begin:$name -->'.length, end).trim();
}

String renderMirror(String source) {
  final template = blockFrom(source, 'template');
  final filled = blockFrom(source, 'filled');
  if (template == null || filled == null) {
    throw StateError(
      '$_source is missing a begin/end template or filled block',
    );
  }
  return '''
<!-- Generated from $_source by tool/sync_flow_prompt.dart. Do not edit. -->

# Fanny flow rules

The prompt `doc/ai-flow-prompt.md` gives people to paste into a chat. The
skill follows the same rules, with the blanks filled from the project
instead of by hand.

## Template

<!-- begin:template -->
$template
<!-- end:template -->

## Filled example (the Fanny demo)

The expected catalog is `example/assets/dev_flows/finish_job.json` plus the
hidden `sign_in` and `add_job` fragments.

<!-- begin:filled -->
$filled
<!-- end:filled -->
''';
}

void main(List<String> args) {
  final source = File(_source);
  if (!source.existsSync()) {
    stderr.writeln('No $_source. Run this from the repository root.');
    exitCode = 2;
    return;
  }
  final wanted = renderMirror(source.readAsStringSync());
  final mirror = File(_mirror);
  final current = mirror.existsSync() ? mirror.readAsStringSync() : null;

  if (args.contains('--check')) {
    if (current != wanted) {
      stderr.writeln(
        '$_mirror is stale. Run: dart run tool/sync_flow_prompt.dart',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln('$_mirror is up to date.');
    return;
  }

  if (current == wanted) {
    stdout.writeln('$_mirror already up to date.');
    return;
  }
  mirror.parent.createSync(recursive: true);
  mirror.writeAsStringSync(wanted);
  stdout.writeln('Wrote $_mirror.');
}
