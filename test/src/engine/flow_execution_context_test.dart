import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  group('FlowExecutionContext', () {
    test('starts with empty steps list', () {
      final ctx = FlowExecutionContext();
      expect(ctx.steps, isEmpty);
    });

    test('addResult appends to steps', () {
      final ctx = FlowExecutionContext();
      final r = StepResult(rawResult: {}, extracted: {});
      ctx.addResult(r);
      expect(ctx.steps, [r]);
    });
  });

  group('FlowExecutionContext.extractFields', () {
    test('extracts flat field', () {
      final raw = {'eventId': 'abc123'};
      final result = FlowExecutionContext.extractFields(raw, {
        'eid': 'eventId',
      });
      expect(result, {'eid': 'abc123'});
    });

    test('extracts nested field with dot notation', () {
      final raw = {
        'data': {'eventId': 'xyz'},
      };
      final result = FlowExecutionContext.extractFields(raw, {
        'eid': 'data.eventId',
      });
      expect(result, {'eid': 'xyz'});
    });

    test('extracts array element with bracket notation', () {
      final raw = {
        'data': [
          {'id': 10, 'name': 'Desk A'},
          {'id': 20, 'name': 'Desk B'},
        ],
      };
      final result = FlowExecutionContext.extractFields(raw, {
        'spaceId': 'data[0].id',
        'spaceName': 'data[0].name',
      });
      expect(result, {'spaceId': 10, 'spaceName': 'Desk A'});
    });

    test('returns empty map when extract map is empty', () {
      final result = FlowExecutionContext.extractFields({'x': 1}, {});
      expect(result, isEmpty);
    });

    test('returns null for out-of-range array index instead of throwing', () {
      final raw = {'data': <dynamic>[], 'count': 0};
      final result = FlowExecutionContext.extractFields(raw, {
        'bookingId': 'data[0].bookingId',
        'count': 'count',
      });
      expect(result['bookingId'], isNull);
      expect(result['count'], 0);
    });
  });
}
