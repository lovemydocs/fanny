/// Resolves a flow `l10n` key to the string shown in the active locale.
///
/// The host app registers [lookup]. Without it, a step that uses `l10n`
/// fails with a clear error. Pass `text` instead when you do not need keys.
class UiTextResolver {
  UiTextResolver._();

  /// Host-provided key lookup. Receives the raw `l10n` value.
  static String Function(String key)? lookup;

  /// Optional reverse of [lookup]: visible string → translation key.
  ///
  /// When set, the finder inspector can offer `{"l10n": "..."}` candidates
  /// for on-screen text. Unknown strings return null.
  static String? Function(String text)? keyForText;

  /// Copies [params] resolving `l10n` into `text` when present.
  ///
  /// `l10n` wins over an existing `text`. Unknown keys throw.
  /// Nested finder maps (`below`, `above`) are resolved the same way.
  static Map<String, dynamic> resolveParams(Map<String, dynamic> params) {
    var out = Map<String, dynamic>.from(params);
    final key = out['l10n'];
    if (key is String && key.trim().isNotEmpty) {
      out = {...out, 'text': resolveKey(key.trim())};
    }
    for (final nestedKey in const ['below', 'above']) {
      final nested = out[nestedKey];
      if (nested is Map) {
        out = {
          ...out,
          nestedKey: resolveParams(Map<String, dynamic>.from(nested)),
        };
      }
    }
    return out;
  }

  /// Looks up [key] via [lookup].
  static String resolveKey(String key) {
    final resolve = lookup;
    if (resolve == null) {
      throw StateError(
        'No l10n lookup registered for "$key". '
        'Set UiTextResolver.lookup or pass text.',
      );
    }
    return resolve(key);
  }

  /// Reverse of [resolveKey] when [keyForText] is registered.
  static String? reverseLookup(String text) {
    final reverse = keyForText;
    if (reverse == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return reverse(trimmed);
  }
}
