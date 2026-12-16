import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

const _checkout = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'ui.tap', params: {}),
  ],
);

const _login = FlowDefinition(
  id: 'login_ui',
  name: 'Login',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'tap', name: 'Tap Sign in', action: 'ui.tap', params: {}),
  ],
);

StepResult get _ok => const StepResult(rawResult: {}, extracted: {});

FlowRunnerState _completed(FlowDefinition flow) =>
    FlowRunnerState.flowCompleted(flow: flow, completedSteps: [_ok]);

void main() {
  setUp(FlowRunArchive.clear);
  tearDown(FlowRunArchive.clear);

  test('starts empty', () {
    expect(FlowRunArchive.isEmpty, isTrue);
    expect(FlowRunArchive.single, isNull);
    expect(FlowRunArchive.runsByFlow, isEmpty);
  });

  test('records a run and exposes it by flow', () {
    final state = _completed(_checkout);
    FlowRunArchive.record(state);

    expect(FlowRunArchive.isEmpty, isFalse);
    expect(FlowRunArchive.isBatch, isFalse);
    expect(FlowRunArchive.single, state);
    expect(FlowRunArchive.forFlow('checkout_ui'), state);
    expect(FlowRunArchive.runsByFlow, {_checkout: state});
  });

  test('ignores an idle run', () {
    FlowRunArchive.record(const FlowRunnerState.idle());
    expect(FlowRunArchive.isEmpty, isTrue);
  });

  test('a new run replaces the old one, screenshots and all', () {
    FlowRunArchive.record(_completed(_checkout));
    final second = _completed(_login);
    FlowRunArchive.record(second);

    expect(FlowRunArchive.runs, hasLength(1));
    expect(FlowRunArchive.forFlow('checkout_ui'), isNull);
    expect(FlowRunArchive.single, second);
  });

  test('records a batch with its elapsed time', () {
    FlowRunArchive.recordBatch({
      'checkout_ui': _completed(_checkout),
      'login_ui': _completed(_login),
    }, elapsed: const Duration(seconds: 12));

    expect(FlowRunArchive.isBatch, isTrue);
    expect(FlowRunArchive.runs, hasLength(2));
    expect(FlowRunArchive.batchElapsed, const Duration(seconds: 12));
    // No single run to re-open when the archive holds a batch.
    expect(FlowRunArchive.single, isNull);
    expect(FlowRunArchive.runsByFlow.keys, containsAll([_checkout, _login]));
  });

  test('a batch of nothing but idle states is not recorded', () {
    FlowRunArchive.recordBatch({'checkout_ui': const FlowRunnerState.idle()});
    expect(FlowRunArchive.isEmpty, isTrue);
  });

  test('notifies on change, and stays quiet on a no-op clear', () {
    final seen = <int>[];
    void listener() => seen.add(FlowRunArchive.generation.value);
    FlowRunArchive.generation.addListener(listener);
    addTearDown(() => FlowRunArchive.generation.removeListener(listener));

    FlowRunArchive.record(_completed(_checkout));
    expect(seen, hasLength(1));

    FlowRunArchive.clear();
    expect(seen, hasLength(2));

    // Already empty: nothing to announce.
    FlowRunArchive.clear();
    expect(seen, hasLength(2));
  });

  test('the archived run still renders a Cucumber report', () {
    FlowRunArchive.record(_completed(_checkout));
    final report = FlowCucumberReport.forBatch(FlowRunArchive.runsByFlow);
    expect(report, isNotNull);
    expect(report, contains('"gherkinDocument"'));
  });
}
