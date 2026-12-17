@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:fanny/src/engine/fanny_context_scan.dart';
import 'package:flutter_test/flutter_test.dart';

/// The harvest, against the app in `example/`.
///
/// The unit tests cover the rules with fixtures; this one keeps the scan
/// honest against a real app, so a change to the example that the scan cannot
/// read shows up here instead of in somebody's prompt.
Map<String, String> _read(String dir, String extension) {
  final out = <String, String>{};
  for (final entity in Directory(dir).listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith(extension)) continue;
    out[entity.path] = entity.readAsStringSync();
  }
  return out;
}

void main() {
  late FannyContext context;
  late Map<String, String> sources;

  setUpAll(() {
    expect(
      Directory('example/lib').existsSync(),
      isTrue,
      reason: 'run from the package root',
    );
    sources = _read('example/lib', '.dart');
    context = FannyContextScan.run(
      sources: sources,
      catalogs: _read('example/assets/dev_flows', '.json'),
    );
  });

  test('every app.* handler the example registers is reported', () {
    final registered = RegExp(r"register\(\s*'(app\.[A-Za-z0-9_]+)'")
        .allMatches(File('example/lib/main.dart').readAsStringSync())
        .map((m) => m.group(1)!)
        .toSet();

    expect(registered, isNotEmpty);
    expect(context.handlers.map((h) => h.action).toSet(), registered);
  });

  test('a handler that returns a literal map reports what it returns', () {
    final reset = context.handlers.firstWhere(
      (h) => h.action == 'app.resetBoard',
    );

    expect(reset.returns, containsAll(['status', 'count']));
  });

  test('every fragment is a flow the catalogs mark hidden', () {
    final hidden = <String>{};
    for (final source in _read('example/assets/dev_flows', '.json').values) {
      final decoded = jsonDecode(source);
      if (decoded is! Map) continue;
      for (final flow in decoded['flows'] as List? ?? const []) {
        if (flow is Map && flow['hidden'] == true) {
          hidden.add(flow['id'] as String);
        }
      }
    }

    expect(hidden, isNotEmpty);
    expect(context.fragments.map((f) => f.id).toSet(), hidden);
  });

  test('the design system types are there for dialogType and primaryType', () {
    expect(context.widgetTypes, containsAll(['AppButton', 'AppDialog']));
  });

  test('the example wires UiTextResolver, so flows can use l10n keys', () {
    expect(context.hasTextResolver, isTrue);
  });

  test('keys are split into the three kinds a flow author cares about', () {
    final usable = context.ofKind(FannyKeyKind.usable).map((k) => k.name);
    final runtime = context.ofKind(FannyKeyKind.runtime).map((k) => k.name);
    final indirect = context.ofKind(FannyKeyKind.indirect).map((k) => k.name);

    // Keys the README's own example flow names.
    expect(usable, containsAll(['laneDone', 'doneButton', 'doneLabel']));
    // Built per row from a message id: a step cannot name it.
    expect(runtime.any((n) => n.contains(r'$')), isTrue);
    expect(usable.any((n) => n.contains(r'$')), isFalse);
    // The nav keys live in appNavItems, which is exactly the trace the skill
    // warns about — and the scan now follows it, so the entry stays as a
    // pointer while the literals themselves are usable.
    expect(indirect, contains('item.navKey'));
  });

  test('a key the app passes through a wrapper is found anyway', () {
    final keys = {for (final key in context.keys) key.name: key};

    // AppField and AppNavItem both take the name as a parameter of their own
    // and build the ValueKey inside, so neither literal ever sits in a
    // ValueKey( call. The flows in example/assets/dev_flows name them all.
    for (final name in ['emailField', 'passwordField', 'navInbox']) {
      expect(keys[name], isNotNull, reason: '$name should be a finder');
      expect(keys[name]!.kind, FannyKeyKind.usable);
      expect(keys[name]!.via, isNotNull);
    }
    // The call site, not the design-system file that holds the ValueKey.
    expect(keys['emailField']!.path, contains('login_page.dart'));
    expect(keys['navInbox']!.via, 'navKey');
  });

  test('no finder is reported for a parameter the app never keys', () {
    // The guard that keeps an apiKey or a licenseKey out of a block people
    // paste into a chat: a parameter is only read when the app itself builds
    // a ValueKey from it somewhere.
    final vias = context.keys.map((k) => k.via).nonNulls.toSet();

    expect(vias, isNotEmpty);
    for (final via in vias) {
      final keyedByIt = RegExp(
        r'Key\(\s*(?:[A-Za-z_][A-Za-z0-9_]*\.)?' +
            RegExp.escape(via) +
            r'\s*\)',
      );

      expect(
        sources.values.any(keyedByIt.hasMatch),
        isTrue,
        reason: '$via is reported as a key parameter, so the app must key it',
      );
    }
  });
}
