import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

const _catalog = '{"flows":[{"id":"recorded","name":"Recorded","steps":[]}]}';

void main() {
  setUp(FlowRecordArchive.clear);
  tearDown(FlowRecordArchive.clear);

  test('starts empty', () {
    expect(FlowRecordArchive.isEmpty, isTrue);
    expect(FlowRecordArchive.latest, isNull);
    expect(FlowRecordArchive.steps, 0);
    expect(FlowRecordArchive.recordedAt, isNull);
  });

  test('keeps a recording with its step count and a timestamp', () {
    FlowRecordArchive.record(_catalog, steps: 7);

    expect(FlowRecordArchive.isEmpty, isFalse);
    expect(FlowRecordArchive.latest, _catalog);
    expect(FlowRecordArchive.steps, 7);
    expect(FlowRecordArchive.recordedAt, isNotNull);
  });

  test('a new recording replaces the old one', () {
    FlowRecordArchive.record(_catalog, steps: 7);
    FlowRecordArchive.record('{"flows":[]}', steps: 1);

    expect(FlowRecordArchive.latest, '{"flows":[]}');
    expect(FlowRecordArchive.steps, 1);
  });

  test('clear drops it and bumps the generation once', () {
    FlowRecordArchive.record(_catalog, steps: 2);
    final before = FlowRecordArchive.generation.value;

    FlowRecordArchive.clear();
    expect(FlowRecordArchive.isEmpty, isTrue);
    expect(FlowRecordArchive.generation.value, before + 1);

    // Clearing an empty archive changes nothing a listener should hear.
    FlowRecordArchive.clear();
    expect(FlowRecordArchive.generation.value, before + 1);
  });
}
