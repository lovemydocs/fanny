# Run your flows in CI

Fanny runs inside your app, and for a long time the honest answer to "can it
fail a build?" was no. It is yes now, with one caveat worth reading first:
this runs your flows under `flutter test`, in a widget test, against the real
widget tree — not on a device. If what you need is a device, you still need
`integration_test` plus `flutter drive`. Everything on this page needs neither,
and no new Fanny API: the example's whole gate is one test file.

The example ships it: [`example/test/flow_gate_test.dart`](../example/test/flow_gate_test.dart).
It runs the same catalog the HUD's **Run All** runs — 18 flows — in about ten
seconds, and exits non-zero when a step fails.

## Why it works at all

`FlowRunnerCubit` is the whole run loop, and it imports no `Material`, no
`BuildContext` and no `Overlay`. The HUD watches it; the HUD does not drive it.
So a widget test can run exactly what a person running the flow by hand runs,
and a failed step is a failed test:

```dart
final cubit = FlowRunnerCubit();
await cubit.runFlow(flow);     // but see "Pump while it runs" below
```

## The five things a host has to do

### 1. Make your wiring reachable from a test

Most apps register handlers, host hooks and config inside `main()`, where a
test cannot reach them. Split the wiring out — everything a flow depends on,
with no `runApp` and no error handler:

```dart
void wireFanny() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  // ...your app handlers, host hooks, extra catalog, UiFlowConfig.configure
}

void main() {
  wireFanny();
  registerFannyServiceExtensions();
  runApp(const MyApp());
}
```

The test calls `wireFanny()` in `setUpAll` and nothing else.

### 2. Load the catalog outside the fake clock

Reading `assets/dev_flows/*.json` is real I/O, and inside `testWidgets` the
clock is fake, so that `Future` never completes — the test sits there until its
own timeout and reports nothing. Load the catalog in `setUpAll`, which runs on
the real clock:

```dart
late List<FlowDefinition> flows;

setUpAll(() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  wireFanny();
  flows = (await FlowCatalogLoader.load()).flows;
});
```

From inside a test body, `tester.runAsync(...)` is the way out.

### 3. Run in `UiFlowPace.fast`

This is the one that costs an afternoon if you miss it. `follow` is the demo
pace: lead-in delays, a longer settle, and a filmstrip screenshot before every
tap. Capturing a frame is real async, and a widget test's fake clock never
finishes it — a tap under `follow` simply never returns. Under `fast` the same
tap takes milliseconds.

```dart
UiFlowConfig.pace.value = UiFlowPace.fast;
```

### 4. Pump while the flow runs

Steps wait for frames and for timers, and in a widget test both only move when
the tester says so, so `await cubit.runFlow(flow)` deadlocks on its first wait.
Start the run, then pump until the state is terminal — on a **real** budget,
because every wait in the driver deadlines on `DateTime.now()` while waking on
`endOfFrame`:

```dart
final run = cubit.runFlow(flow).catchError((Object e) => crash = e);
final clock = Stopwatch()..start();
while (clock.elapsed < const Duration(seconds: 90)) {
  await tester.pump(const Duration(milliseconds: 50));
  final state = cubit.state;
  if (state is FlowRunnerStateFlowCompleted || state is FlowRunnerStateError) {
    break;
  }
}
await run;
```

Counting pumped ticks instead gives the flow about three real seconds, which
looks exactly like a wedged run and is not one.

### 5. Stub what leaves the process

`flutter test` answers every real HTTP request with 400 by design, so a flow
that asserts on a response fails for a reason that says nothing about your app.
Make the client injectable and hand the test a stub — the app's own handler
still runs, only the socket is faked, which is the layer a gate should fake:

```dart
// lib/data/http.dart — not final, so a test can swap it
RecordingClient exampleHttp = RecordingClient(capture: exampleCurlCapture);

// test
exampleHttp = RecordingClient(capture: exampleCurlCapture, inner: MockClient(...));
```

## Steps that ask a person

`ui.ask` and `ui.confirm` open a dialog through `HumanPrompt.contextResolver`
and throw without one. Mark those flows `excludeFromRunAll`, as the example
does with `ask_for_note`, or register a handler that answers them before the
gate runs.

## Reading a failure

Listen to the cubit and print the trail. Label the steps from the **expanded**
flow — the runner inlines every `ui.runFlow` before it starts, so step 2 of a
flow that opens with a fragment is the fragment's first step, and indexing the
file on disk mislabels everything after it:

```dart
final expanded = FlowStepExpander.tryExpand(flow);
```

A failed run reports the step index, the action and the driver's message:

```
  run  9/13 ui.assertAbove {key: jobBoiler, thanKey: jobGutters}
FAIL find_job step 9 (ui.assertAbove): no widget matches key "jobBoiler"
```

## In the workflow

Nothing special — it is a test:

```yaml
- run: flutter test
  working-directory: example
```

`FANNY_GATE_ONLY=find_job,smoke flutter test test/flow_gate_test.dart` narrows
it to a comma-separated list of ids while you debug one flow.

## What this does not cover

- **A real device.** No platform channels, no real network, no renderer. For
  that, keep `integration_test` and `flutter drive` — and for a web-only app, a
  chromedriver on the runner.
- **Anything outside the Flutter tree**, same as everywhere else in Fanny:
  permission prompts, share sheets, the system keyboard.
- **Layout audits.** `ui.auditScreen` reads overflow errors the framework
  reports from inside an `assert`, which a widget test does raise — but the
  flows that rely on a release build still behave differently there.
