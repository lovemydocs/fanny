import 'package:fanny/fanny.dart';
import 'package:flutter_test/flutter_test.dart';

/// One start, one stop, per step — whatever the step does.
///
/// The default capture is a no-op, so stopping it twice showed nothing. A
/// host interceptor is not: it uninstalls its client on `stop`, and the
/// second call throws. The window is the success path, which stops the
/// capture as soon as the handler returns and then goes on to snapshot,
/// extract and check `expect` — anything throwing there lands in the `catch`,
/// which used to stop the capture again. The interceptor's error would then
/// replace the failure the step was reporting.
class _CountingCapture implements FlowTrafficCapture {
  int starts = 0;
  int stops = 0;

  @override
  void start() => starts++;

  @override
  List<String> stop() {
    stops++;
    if (stops > starts) {
      throw StateError('the interceptor was uninstalled twice');
    }
    return const ['curl https://example.test/'];
  }
}

void main() {
  late _CountingCapture capture;

  setUp(() {
    capture = _CountingCapture();
    FlowTraffic.capture = capture;
    FlowHandlerRegistry.instance.clear();
    FlowHandlerRegistry.instance.register(
      'app.ok',
      (params) async => {'status': 'ok'},
    );
    FlowHandlerRegistry.instance.register(
      'app.boom',
      (params) async => throw StateError('the handler failed'),
    );
  });

  tearDown(() {
    FlowTraffic.capture = _NoopCapture();
    FlowHandlerRegistry.instance.clear();
  });

  FlowDefinition flowOf(String action) => FlowDefinition(
    id: 'traffic',
    name: 'Traffic',
    layer: FlowLayer.mw,
    steps: [
      FlowStep(id: 'call', name: 'Call', action: action, params: const {}),
    ],
  );

  test('a step that passes stops the capture once', () async {
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await cubit.runFlow(flowOf('app.ok'));

    expect(cubit.state, isA<FlowRunnerStateFlowCompleted>());
    expect(capture.starts, 1);
    expect(capture.stops, 1);
    final step =
        (cubit.state as FlowRunnerStateFlowCompleted).completedSteps.single;
    expect(step.curlCommands, ['curl https://example.test/']);
  });

  test('a step that fails stops it once, and keeps its own message', () async {
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await cubit.runFlow(flowOf('app.boom'));

    final state = cubit.state;
    expect(state, isA<FlowRunnerStateError>());
    expect(capture.starts, 1);
    expect(capture.stops, 1);
    expect(
      (state as FlowRunnerStateError).errorMessage,
      contains('the handler failed'),
      reason: 'not the interceptor complaining about being stopped twice',
    );
    expect(
      state.completedSteps.single.curlCommands,
      ['curl https://example.test/'],
      reason: 'the calls a failed step made are the ones worth reading',
    );
  });
}

class _NoopCapture implements FlowTrafficCapture {
  @override
  void start() {}

  @override
  List<String> stop() => const [];
}
