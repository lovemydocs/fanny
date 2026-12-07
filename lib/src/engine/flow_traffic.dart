/// Optional capture of outbound HTTP while a step runs.
///
/// The default does nothing. A host can install its own interceptor.
abstract class FlowTrafficCapture {
  void start();

  List<String> stop();
}

class FlowTraffic {
  FlowTraffic._();

  static FlowTrafficCapture capture = _NoopTrafficCapture();
}

class _NoopTrafficCapture implements FlowTrafficCapture {
  @override
  void start() {}

  @override
  List<String> stop() => const [];
}
