const _fieldOrder = ['type', 'text', 'label', 'key'];
final _overflow = RegExp(r'^… [0-9]+ more$');

/// Projects Fanny outline rows into a stable, one-physical-line format.
String compactOutline(List<String> lines) {
  return lines.map(_compactRow).join('\n');
}

bool isTruncatedOutline(List<String> lines) =>
    lines.any(_overflow.hasMatch);

String _compactRow(String line) {
  if (line.contains('\r') || line.contains('\n')) return 'row=${_quote(line)}';
  if (_overflow.hasMatch(line)) return line;
  final fields = <String, String>{};
  var cursor = 0;
  while (cursor < line.length) {
    final nameStart = cursor;
    while (cursor < line.length && _isFieldChar(line.codeUnitAt(cursor))) {
      cursor++;
    }
    if (nameStart == cursor || cursor >= line.length || line[cursor] != '=') {
      return 'row=${_quote(line)}';
    }
    final name = line.substring(nameStart, cursor);
    if (!_fieldOrder.contains(name) || fields.containsKey(name)) {
      return 'row=${_quote(line)}';
    }
    cursor++;
    final valueStart = cursor;
    if (cursor < line.length && line[cursor] == '"') {
      cursor++;
      var escaped = false;
      var closed = false;
      while (cursor < line.length) {
        final char = line[cursor++];
        if (escaped) {
          escaped = false;
        } else if (char == r'\') {
          escaped = true;
        } else if (char == '"') {
          closed = true;
          break;
        }
      }
      if (!closed || escaped) return 'row=${_quote(line)}';
    } else {
      while (cursor < line.length && line[cursor] != ' ') {
        cursor++;
      }
    }
    final value = line.substring(valueStart, cursor);
    if (value.isEmpty || (cursor < line.length && line[cursor] != ' ')) {
      return 'row=${_quote(line)}';
    }
    fields[name] = value;
    while (cursor < line.length && line[cursor] == ' ') {
      cursor++;
    }
  }

  if (fields.isEmpty) return 'row=${_quote(line)}';
  return [
    for (final name in _fieldOrder)
      if (fields.containsKey(name)) '$name=${fields[name]}',
  ].join(' ');
}

bool _isFieldChar(int char) =>
    (char >= 65 && char <= 90) || (char >= 97 && char <= 122);

String _quote(String value) =>
    '"${value.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\r', r'\r').replaceAll('\n', r'\n')}"';
