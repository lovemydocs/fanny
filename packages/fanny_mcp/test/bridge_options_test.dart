import 'package:fanny_mcp/src/bridge_options.dart';
import 'package:fanny_mcp/src/vm_service_client.dart';
import 'package:test/test.dart';

void main() {
  group('BridgeOptions.parse', () {
    test('defaults to the rotating URI file and read-only mode', () {
      final options = BridgeOptions.parse(const []);

      expect(options.uriSource, isA<FileVmServiceUri>());
      expect(options.uriSourceLabel, 'file');
      expect(options.allowMutations, isFalse);
      expect(options.outlineInitialDelayMs, 150);
      expect(options.outlineSampleIntervalMs, 200);
      expect(options.outlineBudgetMs, 1800);
    });

    test('accepts a fixed URI or environment URI as an alternative', () {
      final flag = BridgeOptions.parse([
        '--vm-service-uri',
        'http://127.0.0.1:8181/token=/',
        '--allow-mutations',
      ]);
      final env = BridgeOptions.parse(
        const [],
        environment: const {
          'FANNY_VM_SERVICE_URI': 'http://127.0.0.1:8181/token=/',
        },
      );

      expect(flag.uriSourceLabel, 'flag');
      expect(flag.allowMutations, isTrue);
      expect(env.uriSourceLabel, 'env');
    });

    test('rejects conflicting URI sources and invalid sample settings', () {
      expect(
        () => BridgeOptions.parse([
          '--vm-service-uri-file',
          'uri.txt',
          '--vm-service-uri',
          'http://127.0.0.1:8181/',
        ]),
        throwsFormatException,
      );
      expect(
        () => BridgeOptions.parse(
          ['--vm-service-uri', 'http://127.0.0.1:8181/'],
          environment: const {'FANNY_VM_SERVICE_URI': 'http://127.0.0.1:8181/'},
        ),
        throwsFormatException,
      );
      expect(
        () => BridgeOptions.parse(['--outline-budget-ms', '0']),
        throwsFormatException,
      );
    });
  });
}
