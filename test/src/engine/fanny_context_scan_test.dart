import 'package:fanny/src/engine/fanny_context_scan.dart';
import 'package:flutter_test/flutter_test.dart';

/// Keys of all three kinds, plus the key classes that are not string finders.
const _screen = r'''
class InboxPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final navigator = GlobalKey<NavigatorState>();
    return Column(
      key: const PageStorageKey('inboxScroll'),
      children: [
        FilledButton(key: const ValueKey('archiveAllButton'), onPressed: null),
        TextField(key: const Key('searchField')),
        for (final message in messages)
          Row(key: ValueKey('inboxRow_${message.id}')),
        for (final item in items) NavTile(key: ValueKey(item.navKey)),
        Spacer(key: UniqueKey()),
      ],
    );
  }
}
''';

/// A design-system wrapper that keys its own `TextField` from a parameter of
/// its own, which is how an app with a shared field widget keys a form.
const _wrapper = r"""
class AppField extends StatelessWidget {
  const AppField({required this.fieldKey, this.label});

  final String fieldKey;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return TextField(key: ValueKey(fieldKey), decoration: _decoration(label));
  }
}
""";

/// Call sites for that wrapper, next to three things that must not be read as
/// finders: a secret, a map entry that only looks like a named argument, and a
/// name built at run time.
const _form = r"""
class SignInPage extends StatelessWidget {
  Widget build(BuildContext context) {
    final client = ApiClient(apiKey: 'sk-live-not-a-finder');
    final cached = {'fieldKey': 'notAnArgument'};
    return Column(
      children: [
        AppField(fieldKey: 'emailField', label: 'Email'),
        AppField(fieldKey: 'passwordField', label: 'Password'),
        for (final row in rows) AppField(fieldKey: 'note_${row.id}'),
      ],
    );
  }
}
""";

const _wiring = r'''
void main() {
  UiDriver.registerWidgetType('AppButton', (w) => w is AppButton);
  UiDriver.registerWidgetType('AppDialog', (w) => w is AppDialog);
  UiTextResolver.lookup = AppStrings.lookup;
  FannyAssets.prefixes.add('assets/qa_flows/');

  registry.register('app.seedInbox', (params) async {
    await inbox.seed();
    return {'status': 'ok', 'count': 3};
  });

  registry.register('app.sync', (_) async {
    final result = await repo.sync();
    return {...result, 'action': 'sync'};
  });

  registry.register('app.http', exampleHttpCall);
}
''';

const _catalog = r'''
{
  "flows": [
    {
      "id": "sign_in",
      "name": "Sign in",
      "hidden": true,
      "steps": [
        {"id": "email", "action": "ui.enterText",
         "params": {"key": "emailField", "text": "$params.email"}},
        {"id": "pass", "action": "ui.enterText",
         "params": {"key": "passwordField", "text": "$params.password"}}
      ]
    },
    {
      "id": "smoke",
      "name": "Smoke",
      "steps": [{"id": "go", "action": "ui.tap", "params": {"key": "go"}}]
    }
  ]
}
''';

void main() {
  FannyContext scan() => FannyContextScan.run(
    sources: const {'lib/inbox_page.dart': _screen, 'lib/main.dart': _wiring},
    catalogs: const {'assets/dev_flows/sign_in.json': _catalog},
  );

  group('keys', () {
    test('a plain literal is usable, whether ValueKey or Key', () {
      final names = scan()
          .ofKind(FannyKeyKind.usable)
          .map((k) => k.name)
          .toList();

      expect(names, containsAll(['archiveAllButton', 'searchField']));
    });

    test('a literal with interpolation is run-time, not a finder', () {
      final runtime = scan().ofKind(FannyKeyKind.runtime).single;

      expect(runtime.name, r'inboxRow_${message.id}');
      expect(runtime.kind, FannyKeyKind.runtime);
    });

    test('a key built from a variable is indirect, and worth tracing', () {
      final indirect = scan().ofKind(FannyKeyKind.indirect).single;

      expect(indirect.name, 'item.navKey');
    });

    test('GlobalKey, UniqueKey and PageStorageKey are not string finders', () {
      final names = scan().keys.map((k) => k.name).toList();

      // PageStorageKey holds a scroll position, not a finder, and the other
      // two hold no string at all. Nothing but the four real keys gets in.
      expect(names, isNot(contains('inboxScroll')));
      expect(names, hasLength(4));
    });

    test('a key carries where it was found', () {
      final key = scan().keys.firstWhere((k) => k.name == 'archiveAllButton');

      expect(key.path, 'lib/inbox_page.dart');
      // Dart drops the newline right after the opening quotes, so the class
      // declaration is line 1 of the fixture.
      expect(key.line, 7);
    });

    test('keySources narrows finders but not types or handlers', () {
      final context = FannyContextScan.run(
        sources: const {
          'lib/inbox_page.dart': _screen,
          'lib/main.dart': _wiring,
        },
        keySources: const {'lib/main.dart': _wiring},
      );

      expect(context.keys, isEmpty);
      expect(context.widgetTypes, ['AppButton', 'AppDialog']);
      expect(context.handlers, isNotEmpty);
    });
  });

  group('handlers', () {
    test('a literal map reports the keys a step can extract', () {
      final handler = scan().handlers.firstWhere(
        (h) => h.action == 'app.seedInbox',
      );

      expect(handler.returns, ['status', 'count']);
      expect(handler.partialReturns, isFalse);
    });

    test('a spread map says there is more than the source shows', () {
      final handler = scan().handlers.firstWhere((h) => h.action == 'app.sync');

      expect(handler.returns, ['action']);
      expect(handler.partialReturns, isTrue);
    });

    test('a handler passed by reference reports nothing, not a guess', () {
      final handler = scan().handlers.firstWhere((h) => h.action == 'app.http');

      expect(handler.returns, isEmpty);
    });
  });

  group('catalog', () {
    test('a hidden flow is a fragment, with the params it reads', () {
      final fragment = scan().fragments.single;

      expect(fragment.id, 'sign_in');
      expect(fragment.params, ['email', 'password']);
    });

    test('a visible flow is not a fragment', () {
      expect(scan().fragments.map((f) => f.id), isNot(contains('smoke')));
    });

    test('invalid JSON is skipped, not thrown', () {
      final context = FannyContextScan.run(
        sources: const {'lib/main.dart': _wiring},
        catalogs: const {'bad.json': '{not json'},
      );

      expect(context.fragments, isEmpty);
    });
  });

  test('the wiring a flow should know about', () {
    final context = scan();

    expect(context.hasTextResolver, isTrue);
    expect(context.catalogDirs, ['assets/qa_flows/']);
    expect(context.widgetTypes, ['AppButton', 'AppDialog']);
  });

  group('keys passed through a wrapper', () {
    FannyContext form({Map<String, String>? keySources}) =>
        FannyContextScan.run(
          sources: const {
            'lib/design/app_field.dart': _wrapper,
            'lib/features/auth/sign_in_page.dart': _form,
          },
          keySources: keySources,
        );

    test('a literal passed to a keyed parameter is a usable finder', () {
      final names = form().ofKind(FannyKeyKind.usable).map((k) => k.name);

      expect(names, containsAll(['emailField', 'passwordField']));
    });

    test('it points at the call site, and says what it came through', () {
      final key = form().keys.firstWhere((k) => k.name == 'emailField');

      // The ValueKey is in app_field.dart, but the screen being automated is
      // the one that named the field, so that is the useful line.
      expect(key.path, 'lib/features/auth/sign_in_page.dart');
      expect(key.line, 7);
      expect(key.via, 'fieldKey');
    });

    test('a parameter the code never keys is not a finder, secret or not', () {
      final context = form();

      // Nothing in either file builds a ValueKey from apiKey, so apiKey is not
      // a key parameter and its value stays out of a block people paste into
      // a chat. This is the whole reason the rule is corroboration and not
      // "the name ends in Key".
      expect(
        context.keys.map((k) => k.name),
        isNot(contains('sk-live-not-a-finder')),
      );
      expect(context.keys.map((k) => k.via), isNot(contains('apiKey')));
      expect(context.toPromptBlock(), isNot(contains('sk-live')));
    });

    test('a quoted map entry is not a named argument', () {
      expect(form().keys.map((k) => k.name), isNot(contains('notAnArgument')));
    });

    test('an interpolated value is run-time, the same as a direct key', () {
      final runtime = form().ofKind(FannyKeyKind.runtime).single;

      expect(runtime.name, r'note_${row.id}');
      expect(runtime.via, 'fieldKey');
    });

    test(
      'the wrapper may live outside the directory --feature narrowed to',
      () {
        // The point of the whole pass: the ValueKey is in the design system and
        // the literal is on the screen, so narrowing to the screen must still
        // resolve it.
        final context = form(
          keySources: const {'lib/features/auth/sign_in_page.dart': _form},
        );

        expect(
          context.ofKind(FannyKeyKind.usable).map((k) => k.name),
          containsAll(['emailField', 'passwordField']),
        );
      },
    );

    test('a key written out at its own call site keeps that sighting', () {
      final context = FannyContextScan.run(
        sources: const {
          'lib/design/app_field.dart': _wrapper,
          'lib/features/auth/sign_in_page.dart': _form,
          'lib/a_direct.dart': "TextField(key: ValueKey('emailField'))",
        },
      );
      final matches = context.keys.where((k) => k.name == 'emailField');

      expect(matches, hasLength(1));
      expect(matches.single.via, isNull);
      expect(matches.single.path, 'lib/a_direct.dart');
    });

    test('the block shows the route in, and marks the traced parameter', () {
      final block = form().toPromptBlock();

      expect(
        block,
        contains(
          'emailField   (lib/features/auth/sign_in_page.dart:7, '
          'via fieldKey:)',
        ),
      );
      expect(block, contains('#   fieldKey'));
      expect(block, contains('— literals resolved above'));
    });
  });

  group('the prompt block', () {
    test('fills the blanks the README prompt asks for', () {
      final block = scan().toPromptBlock();

      expect(block, contains('Labels and ValueKeys:'));
      expect(block, contains('Registered types:'));
      expect(block, contains('App handlers (id and what they return):'));
      expect(block, contains('Fragments to call with ui.runFlow:'));
      expect(block, contains('app.seedInbox -> {status, count}'));
      expect(block, contains(r'sign_in — Sign in ($params: email, password)'));
    });

    test('comments out the keys that are not finders', () {
      final block = scan().toPromptBlock();

      expect(block, contains(r'#   inboxRow_${message.id}'));
      expect(block, contains('NOT usable as a finder'));
    });

    test('says none where there is nothing, as the prompt asks', () {
      final block = FannyContextScan.run(
        sources: const {'lib/empty.dart': 'void main() {}'},
      ).toPromptBlock();

      expect(block, contains('Registered types:\nnone'));
      expect(block, contains('Fragments to call with ui.runFlow:\nnone'));
    });
  });
}
