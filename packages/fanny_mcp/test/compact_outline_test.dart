import 'package:fanny_mcp/fanny_mcp.dart';
import 'package:test/test.dart';

void main() {
  group('compactOutline', () {
    test('orders known fields without changing values or row order', () {
      expect(
        compactOutline([
          r'key=save text="Save \"now\"" label="Save action" type=ElevatedButton',
          r'text="Name" type=TextField key=name',
        ]),
        [
          r'type=ElevatedButton text="Save \"now\"" label="Save action" key=save',
          r'type=TextField text="Name" key=name',
        ].join('\n'),
      );
    });

    test('preserves duplicate rows and safely escapes ambiguous rows', () {
      const row = 'key=save text="Save" type=ElevatedButton';
      expect(
        compactOutline([row, row, 'unexpected field "value"']),
        [
          'type=ElevatedButton text="Save" key=save',
          'type=ElevatedButton text="Save" key=save',
          r'row="unexpected field \"value\""',
        ].join('\n'),
      );
    });

    test('keeps the outline truncation marker detectable', () {
      const rows = ['type=Button text="Save"', '… 4 more'];
      expect(isTruncatedOutline(rows), isTrue);
      expect(compactOutline(rows), rows.join('\n'));
      expect(isTruncatedOutline(['type=Button text="Save"']), isFalse);
    });
  });
}
