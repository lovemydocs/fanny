/// Minimal RFC 6902 JSON Patch applicator for Fanny selector repairs.
///
/// Supports only the operations Fanny emits: `test` and `replace`. Paths are
/// JSON Pointers (RFC 6901). The document is mutated in place; callers that
/// need immutability must deep-copy first.
abstract final class JsonPatch {
  /// Applies [patch] to [document].
  ///
  /// Throws [JsonPatchException] when a `test` fails, a path is missing, or an
  /// operation is unsupported.
  static void apply(Object? document, List<dynamic> patch) {
    for (final raw in patch) {
      if (raw is! Map) {
        throw JsonPatchException('Patch entry is not an object');
      }
      final op = raw['op'];
      final path = raw['path'];
      if (op is! String || path is! String) {
        throw JsonPatchException('Patch entry needs string op and path');
      }
      final (parent, key) = _resolveParent(document, path);
      switch (op) {
        case 'test':
          final actual = _read(parent, key);
          if (!_equals(actual, raw['value'])) {
            throw JsonPatchException('Test failed at $path');
          }
        case 'replace':
          if (!_has(parent, key)) {
            throw JsonPatchException('Missing path for replace: $path');
          }
          _write(parent, key, raw['value']);
        default:
          throw JsonPatchException('Unsupported op "$op"');
      }
    }
  }

  /// Deep-copies JSON-compatible values (Map / List / scalars).
  static dynamic deepCopy(dynamic value) {
    if (value is Map) {
      return <String, dynamic>{
        for (final entry in value.entries)
          entry.key.toString(): deepCopy(entry.value),
      };
    }
    if (value is List) {
      return <dynamic>[for (final item in value) deepCopy(item)];
    }
    return value;
  }

  static (Object parent, String key) _resolveParent(
    Object? document,
    String path,
  ) {
    if (path.isEmpty || path == '/') {
      throw JsonPatchException('Cannot replace the document root');
    }
    if (!path.startsWith('/')) {
      throw JsonPatchException('Path must start with /: $path');
    }
    final segments = path
        .substring(1)
        .split('/')
        .map(_unescape)
        .toList(growable: false);
    if (segments.isEmpty || segments.any((s) => s.isEmpty)) {
      throw JsonPatchException('Invalid path: $path');
    }
    Object? node = document;
    for (var i = 0; i < segments.length - 1; i++) {
      node = _read(node, segments[i]);
      if (node == null) {
        throw JsonPatchException('Missing path: $path');
      }
    }
    if (node is! Map && node is! List) {
      throw JsonPatchException('Parent is not a container at $path');
    }
    return (node as Object, segments.last);
  }

  static dynamic _read(Object? node, String key) {
    if (node is Map) return node[key];
    if (node is List) {
      final index = int.tryParse(key);
      if (index == null || index < 0 || index >= node.length) {
        throw JsonPatchException('Invalid array index "$key"');
      }
      return node[index];
    }
    throw JsonPatchException('Cannot read "$key" from ${node.runtimeType}');
  }

  static bool _has(Object parent, String key) {
    if (parent is Map) return parent.containsKey(key);
    if (parent is List) {
      final index = int.tryParse(key);
      return index != null && index >= 0 && index < parent.length;
    }
    return false;
  }

  static void _write(Object parent, String key, dynamic value) {
    if (parent is Map) {
      parent[key] = value;
      return;
    }
    if (parent is List) {
      final index = int.tryParse(key);
      if (index == null || index < 0 || index >= parent.length) {
        throw JsonPatchException('Invalid array index "$key"');
      }
      parent[index] = value;
      return;
    }
    throw JsonPatchException('Cannot write "$key" on ${parent.runtimeType}');
  }

  static String _unescape(String segment) =>
      segment.replaceAll('~1', '/').replaceAll('~0', '~');

  static bool _equals(dynamic left, dynamic right) {
    if (identical(left, right)) return true;
    if (left is num && right is num) return left == right;
    if (left is List && right is List) {
      if (left.length != right.length) return false;
      for (var i = 0; i < left.length; i++) {
        if (!_equals(left[i], right[i])) return false;
      }
      return true;
    }
    if (left is Map && right is Map) {
      if (left.length != right.length) return false;
      for (final key in left.keys) {
        if (!right.containsKey(key) || !_equals(left[key], right[key])) {
          return false;
        }
      }
      return true;
    }
    return left == right;
  }
}

/// Thrown when a JSON Patch cannot be applied cleanly.
final class JsonPatchException implements Exception {
  JsonPatchException(this.message);

  final String message;

  @override
  String toString() => 'JsonPatchException: $message';
}
