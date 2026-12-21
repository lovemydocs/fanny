<!-- Linked from README.md. The surface an agent drives, documented method by method. -->

# Let a tool drive the build

The routes above still hand the JSON back for a person to run. Register the
service surface and a tool can read the screen, try one step, start a flow and
collect the report by itself:

```dart
registerFannyUiHandlers(FlowHandlerRegistry.instance);
registerFannyServiceExtensions(); // ext.fanny.* on the Dart VM Service
```

| Method | Parameters | What it answers |
| --- | --- | --- |
| `ext.fanny.ping` | — | Protocol, loaded flows, registered actions and what they take, whether a run is in progress |
| `ext.fanny.outline` | — | The live screen as finder-ready rows — the same ones **Copy screen outline** copies |
| `ext.fanny.catalog` | — | Every flow with `hidden`, `mutates` and `excludeFromRunAll` |
| `ext.fanny.step` | `action`, `params` | One action against the live tree, no flow and no HUD. A miss answers with the outline |
| `ext.fanny.run` | `flowId` or `json`, `confirm` | Starts a flow (a `json` catalog is linted first) and returns; it does not block |
| `ext.fanny.runAll` | `only`, `confirm` | Starts the catalog the way **Run All** does, and returns; it does not block |
| `ext.fanny.report` | `format`, `flowId` | The last run as `json`, `junit`, `failure` or `cucumber`, or the whole batch as `batch` |
| `ext.fanny.close` | — | Takes the HUD down, the way its **Close** button does, archiving the run |
| `ext.fanny.shot` | — | A PNG of the live frame |
| `ext.fanny.recording` | `action` | `status`, `start`, `stop` or `latest`: drive **Record** and collect the catalog it produced |

Every value is a string, which is what a service extension hands the handler.
The one that catches people out is `step`: the finder goes **inside**
`params`, as a JSON string, not next to `action`.

```
ext.fanny.step  action=ui.tap  params={"key":"doneButton"}
```

A finder written flat is answered with that sentence rather than waited on, so
a wrong shape costs one call instead of a fifteen-second timeout.

An agent reaches these through the Dart MCP server (`dart mcp-server`) with
its `vmService` tool: `connect`, then `callMethod` with the method name and
the `isolateId` from `getVM`. Service extensions are per isolate, so that id
is not optional. `FannyService.handle` is also public and transport-free, for
a host that wants to reach the same surface another way.

For a domain-specific MCP server with compact screen responses and a
read-only-by-default mode, see the companion
[`fanny_mcp` package](../packages/fanny_mcp/README.md). It connects to this
same VM Service surface and does not add dependencies to Fanny's core.

Two things worth knowing before you wire it:

- **It is a separate call, not a flag.** Adding a remote-control surface to an
  app is a decision, so Fanny leaves it to you and puts no build-mode switch
  in the way: it registers in debug, profile and release alike. What differs
  is whether anything is listening. A store release build serves no VM
  Service, and neither does a compiled web build you serve as files, so the
  registration is inert in both. **Web under `flutter run -d chrome` does
  work**: the debug compiler keeps the handlers and the run's own debug
  service dispatches to them, which is how `tool/service_smoke.dart` drives
  the example.
- **`run` and `recording start` answer for the launch, not for the whole
  journey.** Neither blocks: a flow takes minutes and a recording waits for a
  person. What they do wait for is the launch itself being under way, so
  `started: true` is never an answer about a launch that failed. Poll
  `report` and read its `status`: `running` until the flow reaches
  `completed` or `error`.
- **`ping` says what a host action takes**, for every `app.*` registered
  with a [`FannyActionSpec`](host-hooks.md#say-what-your-own-actions-take):
  `actionSpecs` maps the action to its `description`, `requiredParams`,
  `optionalParams` and `returns`. An action registered without one is still
  in `actions`, just with nothing to say about it.
- **Do not poll `ping` for `isRunning`.** It reads like the signal and is a
  different one: it is "the HUD is up", which a *failed* run keeps true on
  purpose, so the tester can read the failure and rerun. A script that waits
  on it waits out its whole budget on exactly the run it exists to catch.
- **Finish with `close`.** A flow that completes returns to Fanny flow and
  takes its HUD with it; a failed one stays up, and only one run is allowed
  at a time, so the next `run` answers "a flow is already running". `close`
  is how a caller says it has read the report — and since closing is what
  archives a run, `report` still answers afterwards.
- **`run` protects the flows you marked.** A flow with `mutates` or
  `excludeFromRunAll` needs `confirm=true`, so a tool cannot wipe your data
  because a model guessed a flow id. `runAll` asks for the same `confirm` when
  anything in the set `mutates`, and names those flows: behind the button
  there is a person pressing it, and out here there is not.

## Running the whole catalog

`ext.fanny.runAll` starts the same set the HUD's **Run All** button offers —
every flow that is neither `hidden` nor `excludeFromRunAll` — through the same
launcher, so each flow starts from Home with the HUD over the app. Name a
different set with `only=a,b,c`: those ids, in that order, including ones the
default set leaves out.

Poll it with `report` and `format=batch`, which is the one answer that
describes the batch rather than a flow:

```json
{
  "status": "running",
  "total": 18, "done": 7, "passed": 6, "failed": 1,
  "elapsedMs": 41280,
  "flows": [
    {"flowId": "smoke", "name": "Smoke", "status": "completed",
     "steps": 5, "ran": 5, "summary": {"success": 5, "failed": 0, "…": 0}},
    {"flowId": "find_job", "name": "Find job", "status": "error",
     "steps": 13, "ran": 9, "summary": {"success": 8, "failed": 1, "…": 0},
     "failures": [{"index": 9, "id": "boiler_above_gutters",
                   "action": "ui.assertAbove", "outcome": "failed",
                   "error": "TimeoutException after 0:00:15.000000: …"}]}
  ],
  "pending": ["theme_tour"]
}
```

`status` is `running` until every flow has finished — **including between two
flows**, when nothing is running and a per-flow report would read `completed`.
Then it is `completed`, `error` if a step failed anywhere, or `stopped` if a
stop left flows unrun. A batch takes its own HUD down when it finishes and
hands back the summary, so `close` has nothing to do after one; it is a failed
*single* run that leaves the HUD up.


## Checking it end to end

`tool/service_smoke.dart` drives the whole surface against a running app:

```sh
cd example && flutter run -d chrome        # any device; note the VM Service URI
dart run tool/service_smoke.dart http://127.0.0.1:PORT/TOKEN=
```

It is dependency-free — the VM Service protocol is JSON-RPC over a WebSocket
and `dart:io` speaks that — so it copies into a host app unchanged. Two of
these methods cannot be covered by the test suite alone: `run` and
`recording start` both walk the live tree for an Overlay, and that walk only
exists in a real app.
