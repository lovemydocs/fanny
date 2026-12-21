import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _rpcTimeout = Duration(seconds: 30);
const _requiredMethods = [
  'ping',
  'outline',
  'catalog',
  'step',
  'run',
  'runAll',
  'report',
  'close',
  'shot',
  'recording',
];

class VmServiceException implements Exception {
  const VmServiceException(this.message, {this.timedOut = false});

  final String message;
  final bool timedOut;

  @override
  String toString() => message;
}

abstract interface class VmServiceUriSource {
  String get label;

  Future<String> read();
}

class FixedVmServiceUri implements VmServiceUriSource {
  const FixedVmServiceUri(this.uri, {required this.label});

  final String uri;

  @override
  final String label;

  @override
  Future<String> read() async => uri;
}

class FileVmServiceUri implements VmServiceUriSource {
  const FileVmServiceUri(this.path);

  final String path;

  @override
  String get label => 'file';

  @override
  Future<String> read() async {
    final hint = 'Start the app with `flutter run --vmservice-out-file="$path"`.';
    try {
      final value = (await File(path).readAsString()).trim();
      if (value.isEmpty) {
        throw VmServiceException('The URI file is empty. $hint');
      }
      return value;
    } on FileSystemException {
      throw VmServiceException(
        'VM Service URI file is unavailable. $hint',
      );
    }
  }
}

/// Validates a VM Service URI and pins the resolved loopback address.
Future<Uri> validateLoopbackUri(String raw) async {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null ||
      !const {'http', 'https', 'ws', 'wss'}.contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.port < 0 ||
      uri.port > 65535) {
    throw const VmServiceException(
      'Invalid VM Service URI. Expected a loopback http(s) or ws(s) URI.',
    );
  }

  final addresses = await _resolveAllowedHost(uri.host);
  if (addresses.isEmpty || addresses.any((address) => !_isLoopback(address))) {
    throw const VmServiceException(
      'VM Service URI must resolve only to loopback (127.0.0.0/8 or ::1). '
      'LAN addresses and non-loopback hosts are not allowed.',
    );
  }

  final host = addresses.first.address;
  final scheme = switch (uri.scheme) {
    'http' => 'ws',
    'https' => 'wss',
    final value => value,
  };
  final path = uri.path.endsWith('/ws')
      ? uri.path
      : '${uri.path.endsWith('/') ? uri.path : '${uri.path}/'}ws';
  return uri.replace(scheme: scheme, host: host, path: path);
}

Future<List<InternetAddress>> _resolveAllowedHost(String host) async {
  if (host.toLowerCase() == 'localhost') {
    try {
      return await InternetAddress.lookup(host);
    } on SocketException {
      throw const VmServiceException(
        'Could not resolve localhost to a loopback address.',
      );
    }
  }
  final address = InternetAddress.tryParse(host);
  if (address != null) return [address];
  throw const VmServiceException(
    'VM Service host must be a loopback IP address or localhost.',
  );
}

bool _isLoopback(InternetAddress address) {
  if (address.type == InternetAddressType.IPv4) {
    return address.rawAddress.first == 127;
  }
  return address.type == InternetAddressType.IPv6 &&
      address.rawAddress.length == 16 &&
      address.rawAddress.take(15).every((byte) => byte == 0) &&
      address.rawAddress.last == 1;
}

class FannyVmClient {
  FannyVmClient({
    required this.uriSource,
    this.isolateId,
    this.rpcTimeout = _rpcTimeout,
  });

  final VmServiceUriSource uriSource;
  final String? isolateId;
  final Duration rpcTimeout;

  _VmConnection? _connection;
  Uri? _connectedUri;
  String? _selectedIsolate;
  bool _closed = false;

  Future<Map<String, Object?>> call(
    String method, {
    Map<String, String> params = const {},
    Duration? timeout,
    bool sameConnection = false,
  }) async {
    final watch = Stopwatch()..start();
    if (!sameConnection) await _ensureConnected(timeout: timeout, watch: watch);
    final connection = _connection;
    final isolate = _selectedIsolate;
    if (connection == null || !connection.isOpen || isolate == null) {
      throw const VmServiceException('The VM Service disconnected.');
    }
    final remaining = _remainingTimeout(timeout, watch);
    try {
      return await connection.extension(
        method,
        isolate,
        params,
        timeout: remaining,
      );
    } on VmServiceException {
      _connection = null;
      _selectedIsolate = null;
      _connectedUri = null;
      connection.abort();
      if (const {'step', 'run', 'runAll', 'close'}.contains(method) ||
          (method == 'recording' &&
              const {'start', 'stop'}.contains(params['action']))) {
        throw const VmServiceException(
          'Action result unknown. The bridge did not retry it. '
          'Inspect the app state before issuing another action.',
        );
      }
      rethrow;
    }
  }

  Future<void> close() async {
    _closed = true;
    final connection = _connection;
    _connection = null;
    _connectedUri = null;
    _selectedIsolate = null;
    await connection?.close();
  }

  Future<void> _ensureConnected({
    Duration? timeout,
    required Stopwatch watch,
  }) async {
    if (_closed) throw const VmServiceException('The bridge is shutting down.');
    final targetUri = await uriSource
        .read()
        .then(validateLoopbackUri)
        .timeout(
          _remainingTimeout(timeout, watch),
          onTimeout: () => throw const VmServiceException(
            'VM Service URI lookup timed out.',
            timedOut: true,
          ),
        );
    if (_connection != null &&
        _connection!.isOpen &&
        targetUri == _connectedUri) {
      return;
    }
    await _dropConnection();

    final connection = await _VmConnection.connect(
      targetUri,
      _remainingTimeout(timeout, watch),
    );
    try {
      final vm = await connection.rpc(
        'getVM',
        const {},
        timeout: _remainingTimeout(timeout, watch),
      );
      final selected = await _selectIsolate(vm);
      final isolate = await connection.rpc(
        'getIsolate',
        {'isolateId': selected},
        timeout: _remainingTimeout(timeout, watch),
      );
      if (isolate['id'] != selected) {
        throw const VmServiceException(
          'The VM Service returned a different isolate than requested.',
        );
      }
      final ping = await connection.extension(
        'ping',
        selected,
        const {},
        timeout: _remainingTimeout(timeout, watch),
      );
      if (ping['ok'] != true) {
        throw const VmServiceException(
          'Fanny is not registered in the selected isolate.',
        );
      }

      if (ping['protocol'] != 1) {
        throw const VmServiceException(
          'Unsupported Fanny protocol; this bridge supports protocol 1.',
        );
      }
      final methods = (ping['methods'] as List<Object?>?) ?? const [];
      final missing = _requiredMethods.where(
        (method) => !methods.contains(method),
      );
      if (missing.isNotEmpty) {
        throw VmServiceException(
          'Fanny protocol 1 is missing methods: ${missing.join(', ')}.',
        );
      }
      _connection = connection;
      _connectedUri = targetUri;
      _selectedIsolate = selected;
    } on VmServiceException {
      await connection.close();
      rethrow;
    } catch (_) {
      await connection.close();
      throw const VmServiceException(
        'Could not verify the VM Service or Fanny protocol. Confirm that the '
        'app is running and Fanny service extensions are registered.',
      );
    }
  }

  Duration _remainingTimeout(Duration? budget, Stopwatch watch) {
    if (budget == null) return rpcTimeout;
    final remaining = budget - watch.elapsed;
    if (remaining <= Duration.zero) {
      throw const VmServiceException(
        'VM Service request timed out.',
        timedOut: true,
      );
    }
    return remaining;
  }

  Future<String> _selectIsolate(Map<String, Object?> vm) async {
    final isolates = (vm['isolates'] as List<Object?>?) ?? const [];
    if (isolates.isEmpty) {
      throw const VmServiceException('The VM Service reports no isolates.');
    }
    if (isolateId case final requested?) {
      final exists = isolates.any(
        (value) => value is Map && value['id'] == requested,
      );
      if (!exists) {
        throw const VmServiceException(
          'The configured isolate ID is not present in the running VM.',
        );
      }
      return requested;
    }

    final main = isolates.whereType<Map>().where(
      (value) => value['name'] == 'main',
    );
    if (main.length == 1) return '${main.single['id']}';
    if (isolates.length == 1 && isolates.single is Map) {
      return '${(isolates.single as Map)['id']}';
    }
    throw const VmServiceException(
      'The VM has multiple isolates and no unique main isolate. '
      'Pass --isolate-id explicitly.',
    );
  }

  Future<void> _dropConnection() async {
    final connection = _connection;
    _connection = null;
    _connectedUri = null;
    _selectedIsolate = null;
    await connection?.close();
  }
}

class _VmConnection {
  _VmConnection(this._socket, this._transport, this._timeout) {
    _socket.listen(
      _onMessage,
      onDone: () {
        _isOpen = false;
        _failAll();
      },
      onError: (Object _) {
        _isOpen = false;
        _failAll();
      },
      cancelOnError: true,
    );
  }

  final WebSocket _socket;
  final Socket _transport;
  final Duration _timeout;
  final Map<int, Completer<Map<String, Object?>>> _pending = {};
  int _nextId = 1;
  bool _isOpen = true;

  bool get isOpen => _isOpen && _socket.readyState == WebSocket.open;

  static Future<_VmConnection> connect(Uri uri, Duration timeout) async {
    final port = uri.hasPort ? uri.port : (uri.scheme == 'wss' ? 443 : 80);
    final client = HttpClient()..findProxy = (_) => 'DIRECT';
    Socket? transport;
    ConnectionTask<Socket>? pending;
    var connected = false;
    var finished = false;
    client.connectionFactory = (target, proxyHost, proxyPort) async {
      if (target.host != uri.host || target.port != port || proxyHost != null) {
        throw const SocketException('VM Service destination changed.');
      }
      final task = await Socket.startConnect(InternetAddress(uri.host), port);
      if (finished) {
        task.cancel();
        throw const SocketException('VM Service connection ended.');
      }
      pending = task;
      transport = await task.socket;
      if (finished) transport?.destroy();
      return task;
    };
    try {
      final socket = await WebSocket.connect(
        uri.toString(),
        customClient: client,
      ).timeout(timeout);
      connected = true;
      return _VmConnection(socket, transport!, timeout);
    } on TimeoutException {
      throw const VmServiceException(
        'Connecting to the VM Service timed out.',
        timedOut: true,
      );
    } on IOException {
      throw const VmServiceException(
        'Could not connect to the Dart VM Service. Confirm the app is running '
        'and the URI file contains its current URI.',
      );
    } finally {
      finished = true;
      if (!connected) {
        pending?.cancel();
        transport?.destroy();
      }
      client.close(force: true);
    }
  }

  Future<Map<String, Object?>> rpc(
    String method,
    Map<String, Object?> params, {
    Duration? timeout,
  }) async {
    if (!isOpen) throw const VmServiceException('The VM Service disconnected.');
    final id = _nextId++;
    final completer = Completer<Map<String, Object?>>();
    _pending[id] = completer;
    try {
      _socket.add(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': id,
          'method': method,
          'params': params,
        }),
      );
      return await completer.future.timeout(
        timeout ?? _timeout,
        onTimeout: () {
          _pending.remove(id);
          _isOpen = false;
          throw VmServiceException(
            'VM Service request "$method" timed out.',
            timedOut: true,
          );
        },
      );
    } on VmServiceException {
      rethrow;
    } catch (_) {
      _pending.remove(id);
      _isOpen = false;
      throw const VmServiceException('The VM Service connection was lost.');
    }
  }

  Future<Map<String, Object?>> extension(
    String method,
    String isolate,
    Map<String, String> params, {
    Duration? timeout,
  }) async {
    final response = await rpc(
      'ext.fanny.$method',
      {'isolateId': isolate, ...params},
      timeout: timeout,
    );
    if (response['ok'] is! bool) {
      throw const VmServiceException(
        'Fanny returned an invalid extension response.',
      );
    }
    return response;
  }

  void _onMessage(Object? raw) {
    if (raw is! String) {
      _isOpen = false;
      _failAll();
      return;
    }
    try {
      final message = jsonDecode(raw);
      if (message is! Map<String, Object?>) {
        throw const FormatException('Expected a VM Service response object.');
      }
      final id = int.tryParse('${message['id']}');
      if (id == null) return;
      final completer = _pending.remove(id);
      if (completer == null) return;
      if (message['error'] is Map) {
        completer.completeError(
          const VmServiceException('The VM Service rejected an RPC request.'),
        );
        return;
      }
      final result = message['result'];
      if (result is Map<String, Object?>) {
        completer.complete(result);
      } else {
        completer.completeError(
          const VmServiceException('The VM Service returned an invalid result.'),
        );
      }
    } on FormatException {
      _isOpen = false;
      _failAll();
    }
  }

  void _failAll() {
    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          const VmServiceException('The VM Service connection was lost.'),
        );
      }
    }
    _pending.clear();
  }

  void abort() {
    _isOpen = false;
    _failAll();
    _transport.destroy();
  }

  Future<void> close() async {
    _isOpen = false;
    _failAll();
    try {
      await _socket.close();
    } on WebSocketException {
      // The socket may already have been closed by the peer.
    }
  }
}
