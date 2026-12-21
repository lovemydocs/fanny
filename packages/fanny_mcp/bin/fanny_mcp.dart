import 'dart:io';

import 'package:dart_mcp/stdio.dart';
import 'package:fanny_mcp/src/bridge_options.dart';
import 'package:fanny_mcp/src/fanny_mcp_server.dart';

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    stderr.write(bridgeUsage);
    return;
  }

  late final BridgeOptions options;
  try {
    options = BridgeOptions.parse(args, environment: Platform.environment);
  } on FormatException catch (error) {
    stderr
      ..writeln('fanny_mcp: ${error.message}')
      ..write(bridgeUsage);
    exitCode = 64;
    return;
  }

  final server = FannyMcpServer(
    stdioChannel(input: stdin, output: stdout),
    options,
  );
  await server.done;
}
