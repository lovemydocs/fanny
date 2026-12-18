import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:http/http.dart' as http;

/// Captures outbound requests as cURL while a Fanny step runs.
class ExampleCurlCapture implements FlowTrafficCapture {
  final List<String> _commands = [];
  bool _active = false;

  bool get isActive => _active;

  void record(String curl) {
    if (_active) _commands.add(curl);
  }

  @override
  void start() {
    _commands.clear();
    _active = true;
  }

  @override
  List<String> stop() {
    _active = false;
    return List.unmodifiable(_commands);
  }
}

/// [http.Client] that forwards to the inner client and records each call.
class RecordingClient extends http.BaseClient {
  RecordingClient({required this.capture, http.Client? inner})
    : _inner = inner ?? http.Client();

  final ExampleCurlCapture capture;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (capture.isActive) {
      capture.record(_toCurl(request));
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();

  static String _toCurl(http.BaseRequest request) {
    final buffer = StringBuffer('curl -X ${request.method}');
    buffer.write(" '${request.url}'");
    request.headers.forEach((key, value) {
      buffer.write(" \\\n  -H '$key: $value'");
    });
    if (request is http.Request && request.body.isNotEmpty) {
      final escaped = request.body.replaceAll("'", r"'\''");
      buffer.write(" \\\n  --data '$escaped'");
    }
    return buffer.toString();
  }
}

/// Shared capture + client used by network handlers in the example.
final exampleCurlCapture = ExampleCurlCapture();

/// The client `app.http` goes through.
///
/// Not final: `flutter test` fails every real request by design, so the CI
/// gate in `test/flow_gate_test.dart` swaps in a `RecordingClient` wrapping a
/// stub. The flow still runs the real handler — only the socket is faked.
RecordingClient exampleHttp = RecordingClient(capture: exampleCurlCapture);

Future<Map<String, dynamic>> exampleHttpCall(
  Map<String, dynamic> params,
) async {
  final method = (params['method']?.toString() ?? 'GET').toUpperCase();
  final url = params['url']?.toString();
  if (url == null || url.isEmpty) {
    throw ArgumentError('url is required for app.http');
  }

  final uri = Uri.parse(url);
  final headers = <String, String>{
    'Accept': 'application/json',
    if (params['body'] != null) 'Content-Type': 'application/json',
  };

  late http.Response response;
  switch (method) {
    case 'GET':
      response = await exampleHttp
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
    case 'POST':
      final body = params['body'];
      final encoded = body is String
          ? body
          : jsonEncode(body is Map ? body : <String, dynamic>{});
      response = await exampleHttp
          .post(uri, headers: headers, body: encoded)
          .timeout(const Duration(seconds: 10));
    default:
      throw ArgumentError('Unsupported method "$method" for app.http');
  }

  final decoded = _tryDecode(response.body);
  return {
    'statusCode': response.statusCode,
    'ok': response.statusCode >= 200 && response.statusCode < 300,
    'body': decoded,
    if (decoded is Map<String, dynamic>) ...decoded,
    if (decoded is List) 'items': decoded,
  };
}

Object? _tryDecode(String raw) {
  if (raw.isEmpty) return null;
  try {
    return jsonDecode(raw);
  } catch (_) {
    return raw;
  }
}
