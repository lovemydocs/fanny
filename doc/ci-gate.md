# Run your flows in CI

Fanny runs inside your app, and for a long time the honest answer to "can it
fail a build?" was no. It is yes now, with one caveat worth reading first:
this runs your flows under `flutter test`, in a widget test, against the real
widget tree — not on a device. That is the fast gate, the one every pull
request can afford, and it needs no new Fanny API: the example's whole gate is
one test file. [On a real device](#on-a-real-device) below is the other half,
for a nightly run.

The example ships it: [`example/test/flow_gate_test.dart`](../example/test/flow_gate_test.dart).
It runs the same catalog the HUD's **Run All** runs — 18 flows — in about ten
seconds, and exits non-zero when a step fails.

## Start by writing the file

```sh
dart run fanny:fanny_gate --install \
  --import package:my_app/main.dart --app "const MyApp()" --wiring "wireFanny()"
```

That writes `test/flow_gate_test.dart` with the five things below already
handled, and the file is then yours — it imports nothing of Fanny's beyond
the public API, so you can read every line of it. Run
`dart run fanny:fanny_gate` on its own to see it first, or `--stdout` to pipe
it somewhere else. The one thing it cannot know is what your app talks to
over the network, which it leaves as a marked `TODO` (point 4 below).

| Flag | |
| --- | --- |
| `--install` | Write the file. Without it the command prints what it would write and changes nothing |
| `--out <path>` | Where to write it; default `test/flow_gate_test.dart` |
| `--import <uri>` | A package import the file needs — repeat it for each one |
| `--app "<expr>"` | The widget expression to pump, such as `const MyApp()` |
| `--wiring "<expr>"` | The call that registers your handlers, hooks and config |
| `--force` | Overwrite a file that is already there |
| `--stdout` | Print the file instead of writing it, for a pipe |

Leave a flag out and the placeholder stays in the file with a comment on it;
the command lists the ones you still have to fill in.

The rest of this page is what that file does and why, because a generated
file you do not understand is a generated file you cannot debug. The example
ships the generator's own output as
[`example/test/gate_template.dart`](../example/test/gate_template.dart), and
CI compiles it and runs it on every pull request.

## Why it works at all

`FlowRunnerCubit` is the whole run loop, and it imports no `Material`, no
`BuildContext` and no `Overlay`. The HUD watches it; the HUD does not drive it.
So a widget test can run exactly what a person running the flow by hand runs,
and a failed step is a failed test:

```dart
final cubit = FlowRunnerCubit();
await cubit.runFlow(flow);     // but see "Pump while it runs" below
```

## The five things a host has to do, and why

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

## A step that never returns

A CI run is where a wedged step costs the most: nothing is watching, and the
job burns its whole budget before a harness timeout kills it without naming
the step. Nothing has a deadline by default, so set one for the gate:

```dart
UiFlowConfig.stepTimeout = const Duration(seconds: 30);
```

A single slow step can ask for more with `timeoutSeconds` in its own JSON.
`ui.confirm` and `ui.ask` are exempt — they wait for a person — which is
another reason to keep them out of the gate, as above. The budget is real
clock, not pumped ticks, so it means the same here as it does on a device.
`fanny_gate --install` does not set it for you: it is your call what a step
in your app is allowed to take.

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
  run  9/13 ui.assertAbove {key: jobBoilerX, thanKey: jobGutters, timeoutSeconds: 15}
  FAIL 9: TimeoutException after 0:00:15.000000: Timed out after 15s waiting for key=jobBoilerX (exists=0, visible=0, needed exists index 0, nearMiss=no match)
FAIL find_job (8 steps, 15s)
```

## In the workflow

Nothing special — it is a test:

```yaml
- run: flutter test
  working-directory: example
```

`FANNY_GATE_ONLY=find_job,smoke flutter test test/flow_gate_test.dart` narrows
it to a comma-separated list of ids while you debug one flow.

## On a real device

A widget test's clock is fake, which is what buys the ten seconds — and what
it costs is every behaviour that needs a frame the engine actually painted:
the filmstrip captured before a tap, the screenshot attached to a failure, a
drag whose twelve pointer moves a `DragTarget` only sees frame by frame.

**`integration_test` plus `flutter drive` is not the answer, and it looks like
it.** `IntegrationTestWidgetsFlutterBinding` is a live binding with a real
clock, but its frames still happen when the harness pumps, not when the engine
paints. The example's `finish_job` failed there, deterministically and at two
pump rates, while passing in the real app: the harness was wrong, not the
product.

So drive the app as an app. [`tool/device_gate.dart`](../tool/device_gate.dart)
connects to a running build over the Dart VM Service and uses Fanny's own
[service surface](service-extensions.md): `ext.fanny.catalog` to find the
**Run All** flows, `ext.fanny.run` to start each one, `ext.fanny.report` to
read what happened, `ext.fanny.close` to take the HUD down before the next.
Nothing is faked — not the clock, not the renderer, not the network.

```sh
cd example && flutter run -d chrome          # note the VM Service URI
dart run tool/device_gate.dart http://127.0.0.1:PORT/TOKEN= \
  --report-dir=build/device-reports
```

```
→ 18 of 23 flows are in Run All

ok   check_in_guest (11 steps, 10s)
...
FAIL find_job (8 steps, 25s) — error
       step 9 boiler_above_gutters (ui.assertAbove): failed — TimeoutException
       after 0:00:15.000000: Timed out after 15s waiting for key=jobBoilerX
       (exists=0, visible=0, needed exists index 0, nearMiss=no match)

17/18 passed, failed: find_job
```

`--only=id,id` narrows it, `--timeout=180` is the per-flow budget, and
`--report-dir` writes each run's JSON report — the same one the HUD exports,
calls and all. The exit code is 0 or 1, so it gates.

[`.github/workflows/device.yml`](../.github/workflows/device.yml) runs it
nightly on a runner: `xvfb-run flutter run -d chrome` in the background, grep
the URI out of the log, run the gate, upload the reports. It is a separate
workflow on purpose — two minutes in a browser, with a real API behind it, is
not something a one-line pull request should wait on.

`ext.fanny.*` answers on web **only under `flutter run`**, where the debug
compiler keeps the handlers; a compiled web build served as files has nothing
listening. On every other platform the gate needs a build that serves a VM
Service, which is any debug or profile build.

## What this does not cover

- **A real device.** No platform channels, no real network, no renderer, and a
  fake clock in front of all three. [On a real device](#on-a-real-device) is
  the answer, and it is a different run, not a flag on this one.
- **Anything outside the Flutter tree**, same as everywhere else in Fanny:
  permission prompts, share sheets, the system keyboard.
- **Layout audits.** `ui.auditScreen` reads overflow errors the framework
  reports from inside an `assert`, which a widget test does raise — but the
  flows that rely on a release build still behave differently there.
