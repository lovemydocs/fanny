import 'dart:convert';

import 'package:fanny/src/models/flow_definition.dart';

/// Result of parsing clipboard text as a Fanny flow catalog.
sealed class FlowCatalogPasteResult {}

final class FlowCatalogPasteOk extends FlowCatalogPasteResult {
  FlowCatalogPasteOk(this.flows);

  final List<FlowDefinition> flows;
}

final class FlowCatalogPasteError extends FlowCatalogPasteResult {
  FlowCatalogPasteError(this.message);

  final String message;
}

/// Parses clipboard / chat text into Fanny flows.
///
/// Accepts a catalog object with a `flows` array. If the text contains a
/// fenced code block (```json or bare ```), the interior is used.
abstract final class FlowCatalogPaste {
  static final _fencePattern = RegExp(
    r'```(?:json)?\s*\n?(.*?)\n?```',
    caseSensitive: false,
    dotAll: true,
  );

  /// Returns flows on success, or a short error message for the UI.
  ///
  /// [allowEmpty] accepts `{"flows":[]}` as an empty success. Paste keeps
  /// the default so an empty clipboard still reports an error.
  static FlowCatalogPasteResult parse(String raw, {bool allowEmpty = false}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return FlowCatalogPasteError(
        allowEmpty ? 'Catalog is empty' : 'Clipboard is empty',
      );
    }

    final jsonText = _extractJsonText(trimmed);
    late final Object decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException catch (e) {
      return FlowCatalogPasteError('Invalid JSON: ${e.message}');
    }

    if (decoded is! Map) {
      return FlowCatalogPasteError(
        'Expected a catalog object with a flows array',
      );
    }
    final flowsRaw = decoded['flows'];
    if (flowsRaw is! List) {
      return FlowCatalogPasteError('Catalog must include a flows array');
    }
    if (flowsRaw.isEmpty) {
      if (allowEmpty) return FlowCatalogPasteOk(const []);
      return FlowCatalogPasteError('flows array is empty');
    }

    final flows = <FlowDefinition>[];
    for (var i = 0; i < flowsRaw.length; i++) {
      final item = flowsRaw[i];
      if (item is! Map) {
        return FlowCatalogPasteError('Flow at index $i is not an object');
      }
      try {
        flows.add(FlowDefinitionJson.fromJson(Map<String, dynamic>.from(item)));
      } catch (e) {
        return FlowCatalogPasteError('Could not parse flow at index $i: $e');
      }
    }
    return FlowCatalogPasteOk(flows);
  }

  static String _extractJsonText(String text) {
    final match = _fencePattern.firstMatch(text);
    if (match != null) {
      final inner = match.group(1)?.trim();
      if (inner != null && inner.isNotEmpty) return inner;
    }
    return text;
  }
}
