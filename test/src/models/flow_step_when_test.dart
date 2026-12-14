import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  group('FlowStepWhen.platform', () {
    test('fromJson accepts a single platform string', () {
      final when = FlowStepWhenJson.fromJson({'platform': 'Web'});

      expect(when, isNotNull);
      expect(when!.platforms, ['web']);
      expect(when.matchesPlatform('web'), isTrue);
      expect(when.matchesPlatform('ios'), isFalse);
    });

    test('fromJson accepts a platform list', () {
      final when = FlowStepWhenJson.fromJson({
        'platform': ['iOS', 'Android'],
      });

      expect(when!.platforms, ['ios', 'android']);
      expect(when.matchesPlatform('android'), isTrue);
      expect(when.matchesPlatform('web'), isFalse);
    });

    test('null platforms matches every runtime', () {
      const when = FlowStepWhen(visible: {'key': 'laneOpen'});
      expect(when.matchesPlatform('web'), isTrue);
      expect(when.matchesPlatform('ios'), isTrue);
    });

    test('fromJson keeps visible alongside platform', () {
      final when = FlowStepWhenJson.fromJson({
        'platform': 'ios',
        'visible': {'key': 'doneButton'},
        'skipGroup': true,
      });

      expect(when!.platforms, ['ios']);
      expect(when.visible, {'key': 'doneButton'});
      expect(when.skipGroup, isTrue);
    });
  });
}
