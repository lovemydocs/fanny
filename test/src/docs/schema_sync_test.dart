@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `schema/fanny-flow.schema.json` is published, and nothing used to watch it.
///
/// Editors fetch it by `$id` to validate a flow while somebody types, so the
/// day a step gains a field and the schema does not, every one of those
/// editors starts underlining valid JSON — and no test here would have said a
/// word. These three guards are cheap and need no JSON Schema package, which
/// matters: `dev_dependencies` is `flutter_test` and `flutter_lints`, and the
/// package itself depends on nothing but the SDK.
///
/// What the schema cannot check is inside `params`, which is a free object by
/// design: a misspelled finder validates. That is `fanny_lint`'s job.

/// The schema's `$defs`, by name.
Map<String, dynamic> _defs(Map<String, dynamic> schema) =>
    (schema[r'$defs'] as Map).cast<String, dynamic>();

/// The keys a `fromJson` reads, taken from the extension that holds it.
///
/// Each parser lives in its own `extension <Name> on <Type>`, so the block
/// between one header and the next is exactly one def's worth of `json['x']`.
Set<String> _keysRead(String source, String extensionName) {
  final start = source.indexOf('extension $extensionName on ');
  if (start < 0) return const {};
  final next = RegExp(r'^extension ', multiLine: true)
      .allMatches(source)
      .map((m) => m.start)
      .firstWhere((at) => at > start, orElse: () => source.length);
  final block = source.substring(start, next);
  return RegExp(
    r"json\['([A-Za-z]+)'\]",
  ).allMatches(block).map((m) => m.group(1)!).toSet();
}

/// Checks [value] against the def named [defName], the way the schema states
/// it: required keys, unknown keys where `additionalProperties` is false,
/// `enum`, and the scalar types. Driven by the schema itself, so the rules
/// live in one place and this only walks them.
void _check(
  Map<String, dynamic> schema,
  String defName,
  Object? value,
  String path,
  List<String> errors,
) {
  final def = (_defs(schema)[defName] as Map).cast<String, dynamic>();
  _checkObject(schema, def, value, path, errors);
}

void _checkObject(
  Map<String, dynamic> schema,
  Map<String, dynamic> def,
  Object? value,
  String path,
  List<String> errors,
) {
  if (value is! Map) {
    errors.add('$path: expected an object, got ${value.runtimeType}');
    return;
  }
  final props = (def['properties'] as Map?)?.cast<String, dynamic>() ?? {};
  for (final required in (def['required'] as List?) ?? const []) {
    if (!value.containsKey(required)) {
      errors.add('$path: missing required "$required"');
    }
  }
  if (def['additionalProperties'] == false) {
    for (final key in value.keys) {
      if (!props.containsKey(key)) errors.add('$path: unknown key "$key"');
    }
  }

  value.forEach((key, child) {
    final prop = props[key] as Map?;
    if (prop == null) return; // reported above when it is not allowed
    _checkValue(
      schema,
      prop.cast<String, dynamic>(),
      child,
      '$path.$key',
      errors,
    );
  });
}

void _checkValue(
  Map<String, dynamic> schema,
  Map<String, dynamic> prop,
  Object? value,
  String path,
  List<String> errors,
) {
  final ref = prop[r'$ref'] as String?;
  if (ref != null) {
    final name = ref.split('/').last;
    // A finder takes any key: the driver grows new ones and the schema says
    // so with additionalProperties: true.
    if (name == 'finder') return;
    _check(schema, name, value, path, errors);
    return;
  }

  final options = prop['enum'] as List?;
  if (options != null && !options.contains(value)) {
    errors.add('$path: "$value" is not one of $options');
  }

  switch (prop['type'] as String?) {
    case 'string':
      if (value is! String) errors.add('$path: expected a string');
    case 'boolean':
      if (value is! bool) errors.add('$path: expected a boolean');
    case 'integer':
      if (value is! int) errors.add('$path: expected an integer');
    case 'number':
      if (value is! num) errors.add('$path: expected a number');
    case 'object':
      if (value is! Map) errors.add('$path: expected an object');
    case 'array':
      if (value is! List) {
        errors.add('$path: expected an array');
        return;
      }
      final items = (prop['items'] as Map?)?.cast<String, dynamic>();
      if (items == null) return;
      for (final (index, item) in value.indexed) {
        _checkValue(schema, items, item, '$path[$index]', errors);
      }
  }
}

void main() {
  final file = File('schema/fanny-flow.schema.json');
  final schema = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final model = File('lib/src/models/flow_definition.dart').readAsStringSync();

  group('the published flow schema', () {
    test('describes every key the parsers read, and no key they ignore', () {
      // extension in flow_definition.dart -> def in the schema
      const pairs = {
        'FlowDefinitionJson': 'flow',
        'FlowStepJson': 'step',
        'FlowStepWhenJson': 'when',
        'FlowStepRepeatJson': 'repeat',
        'FlowStepRequireJson': 'assertion',
      };

      final drift = <String>[];
      pairs.forEach((extensionName, defName) {
        final read = _keysRead(model, extensionName);
        expect(
          read,
          isNotEmpty,
          reason: '$extensionName moved or was renamed; this test went blind',
        );
        final described = ((_defs(schema)[defName] as Map)['properties'] as Map)
            .keys
            .cast<String>()
            .toSet();

        for (final key in read.difference(described)) {
          drift.add('$defName: the parser reads "$key", the schema omits it');
        }
        for (final key in described.difference(read)) {
          drift.add('$defName: the schema describes "$key", nothing reads it');
        }
      });

      expect(
        drift,
        isEmpty,
        reason:
            'Editors validate against the published copy of this file, so a '
            'field the schema does not know underlines valid JSON for '
            'everyone using it.\n${drift.join('\n')}',
      );
    });

    test('accepts the catalogs the example actually ships', () {
      final files =
          Directory('example/assets/dev_flows')
              .listSync()
              .whereType<File>()
              .where((f) => f.path.endsWith('.json'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(files, isNotEmpty, reason: 'run from the package root');

      final errors = <String>[];
      for (final catalog in files) {
        final name = catalog.uri.pathSegments.last;
        final decoded = jsonDecode(catalog.readAsStringSync());
        if (decoded is! Map<String, dynamic>) {
          errors.add('$name: not an object');
          continue;
        }
        // The wrapper, as the loader reads it.
        for (final key in decoded.keys) {
          if (key != r'$schema' && key != 'flows') {
            errors.add('$name: unknown top-level key "$key"');
          }
        }
        final flows = decoded['flows'];
        if (flows is! List) {
          errors.add('$name: no "flows" array');
          continue;
        }
        for (final (index, flow) in flows.indexed) {
          _check(schema, 'flow', flow, '$name flows[$index]', errors);
          if (flow is! Map) continue;
          for (final (at, step) in (flow['steps'] as List? ?? []).indexed) {
            _check(
              schema,
              'step',
              step,
              '$name flows[$index].steps[$at]',
              errors,
            );
          }
        }
      }

      expect(errors, isEmpty, reason: errors.join('\n'));
    });

    test('points at itself, wherever it is published from', () {
      expect(
        schema[r'$id'],
        'https://raw.githubusercontent.com/lovemydocs/fanny/main/'
        '${file.path}',
        reason:
            'Editors fetch the schema by this URL. Move the file and the '
            'id has to move with it.',
      );
    });
  });
}
