import 'vm_service_client.dart';

class BridgeOptions {
  const BridgeOptions({
    required this.uriSource,
    required this.uriSourceLabel,
    this.isolateId,
    this.allowMutations = false,
    this.outlineInitialDelayMs = 150,
    this.outlineSampleIntervalMs = 200,
    this.outlineBudgetMs = 1800,
  });

  final VmServiceUriSource uriSource;
  final String uriSourceLabel;
  final String? isolateId;
  final bool allowMutations;
  final int outlineInitialDelayMs;
  final int outlineSampleIntervalMs;
  final int outlineBudgetMs;

  static BridgeOptions parse(
    List<String> args, {
    Map<String, String> environment = const {},
  }) {
    String? uriFile;
    String? uri;
    String? isolateId;
    var allowMutations = false;
    var initialDelay = 150;
    var sampleInterval = 200;
    var budget = 1800;

    for (var index = 0; index < args.length; index++) {
      final arg = args[index];
      if (arg == '--allow-mutations') {
        allowMutations = true;
        continue;
      }
      if (arg == '--help' || arg == '-h') continue;

      final separator = arg.indexOf('=');
      final name = separator < 0 ? arg : arg.substring(0, separator);
      final value = separator < 0
          ? (index + 1 < args.length ? args[++index] : null)
          : arg.substring(separator + 1);
      if (value == null || value.isEmpty || value.startsWith('--')) {
        throw FormatException('Missing value for $name.');
      }
      switch (name) {
        case '--vm-service-uri-file':
          if (uriFile != null) {
            throw const FormatException(
              '--vm-service-uri-file may only be specified once.',
            );
          }
          uriFile = value;
        case '--vm-service-uri':
          if (uri != null) {
            throw const FormatException(
              '--vm-service-uri may only be specified once.',
            );
          }
          uri = value;
        case '--isolate-id':
          if (isolateId != null) {
            throw const FormatException(
              '--isolate-id may only be specified once.',
            );
          }
          isolateId = value;
        case '--outline-initial-delay-ms':
          initialDelay = _parseDurationFlag(name, value, minimum: 0);
        case '--outline-sample-interval-ms':
          sampleInterval = _parseDurationFlag(name, value, minimum: 1);
        case '--outline-budget-ms':
          budget = _parseDurationFlag(name, value, minimum: 1);
        default:
          throw FormatException('Unknown option "$name".');
      }
    }

    final envUri = environment['FANNY_VM_SERVICE_URI']?.trim();
    if (uri != null && envUri != null && envUri.isNotEmpty) {
      throw const FormatException(
        'Use only one of --vm-service-uri and FANNY_VM_SERVICE_URI.',
      );
    }
    if (uriFile != null &&
        (uri != null || (envUri != null && envUri.isNotEmpty))) {
      throw const FormatException(
        'Use either --vm-service-uri-file or a fixed URI source, not both.',
      );
    }

    final fixedUri = uri ?? (envUri == null || envUri.isEmpty ? null : envUri);
    final source = uriFile != null
        ? FileVmServiceUri(uriFile)
        : fixedUri != null
        ? FixedVmServiceUri(fixedUri, label: uri != null ? 'flag' : 'env')
        : const FileVmServiceUri('.fanny-vm-uri');
    final sourceLabel = uriFile != null
        ? 'file'
        : fixedUri == null
        ? 'file'
        : uri != null
        ? 'flag'
        : 'env';

    return BridgeOptions(
      uriSource: source,
      uriSourceLabel: sourceLabel,
      isolateId: isolateId,
      allowMutations: allowMutations,
      outlineInitialDelayMs: initialDelay,
      outlineSampleIntervalMs: sampleInterval,
      outlineBudgetMs: budget,
    );
  }

  static int _parseDurationFlag(
    String name,
    String value, {
    required int minimum,
  }) {
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < minimum || parsed > 30000) {
      throw FormatException('$name must be between $minimum and 30000 ms.');
    }
    return parsed;
  }
}

const bridgeUsage = '''
Usage: fanny_mcp [options]

Options:
  --vm-service-uri-file PATH  Read and refresh the URI written by flutter run
                              (default: .fanny-vm-uri)
  --vm-service-uri URI        Use a fixed VM Service URI instead
  --isolate-id ID             Select an isolate if the VM has no unique main
  --allow-mutations           Enable step, run, run_all, close and recording
                              start/stop tools
  --outline-initial-delay-ms  Delay before the first post-step snapshot (150)
  --outline-sample-interval-ms Sampling interval (200)
  --outline-budget-ms         Total stabilization budget (1800)
  -h, --help                  Show this help

FANNY_VM_SERVICE_URI is an alternative to --vm-service-uri.
Only loopback VM Service destinations are accepted.
''';
