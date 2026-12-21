import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('suggests a similar unique key deterministically', () {
    final repair = SelectorRepair.suggest(
      finder: 'key',
      previousValue: 'saveBtn',
      candidates: const [
        {'key': 'saveButton', 'text': 'Save', 'type': 'ElevatedButton'},
      ],
    );

    expect(repair?.replacement, 'saveButton');
    expect(repair?.signals, contains('similar-key'));
    expect(repair?.score, greaterThanOrEqualTo(0.62));
  });

  test('abstains when candidates tie or similarity is weak', () {
    expect(
      SelectorRepair.suggest(
        finder: 'key',
        previousValue: 'saveBtn',
        candidates: const [
          {'key': 'saveBtn1'},
          {'key': 'saveBtn2'},
        ],
      ),
      isNull,
    );
    expect(
      SelectorRepair.suggest(
        finder: 'key',
        previousValue: 'saveBtn',
        candidates: const [
          {'key': 'cancelDialog'},
        ],
      ),
      isNull,
    );
  });

  test('text and label repairs replace the corresponding finder field', () {
    final textRepair = SelectorRepair.suggest(
      finder: 'text',
      previousValue: 'Save now',
      candidates: const [
        {'key': 'saveButton', 'text': 'Save new'},
      ],
    );
    final labelRepair = SelectorRepair.suggest(
      finder: 'label',
      previousValue: 'Save now',
      candidates: const [
        {'key': 'saveButton', 'label': 'Save new'},
      ],
    );

    expect(textRepair?.replacement, 'Save new');
    expect(labelRepair?.replacement, 'Save new');
  });
}
