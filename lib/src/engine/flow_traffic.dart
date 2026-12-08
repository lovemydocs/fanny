/// Optional capture of outbound HTTP while a step runs.
///
/// The default does nothing. A host can install its own interceptor.
abstract class FlowTrafficCapture {
  void start();

  List<String> stop();
}

/// Holds the active [FlowTrafficCapture] used while a step runs.
class FlowTraffic {
  FlowTraffic._();

  /// Defaults to a no-op. Host apps assign an HTTP interceptor here.
  static FlowTrafficCapture capture = _NoopTrafficCapture();
}

class _NoopTrafficCapture implements FlowTrafficCapture {
  @override
  void start() {}

  @override
  List<String> stop() => const [];
}
