<p align="center">
  <a href="https://github.com/lovemydocs/fanny">
    <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny-banner.jpg?v=1.6.0" alt="Fanny" />
  </a>
</p>

<p align="center">
  <strong>UI test flows for Flutter that anyone on the team can run, and that QA
  can fix without writing Dart.</strong>
</p>

<p align="center">
  A flow is a JSON file. A small HUD runs it against the <strong>live</strong> app —
  taps, text, dialogs, waits — with no driver process, no test target and no
  second project. When a step fails you get
  <a href="https://github.com/lovemydocs/fanny/blob/main/doc/reports.md"><strong>a report with screenshots</strong></a>,
  not a stack trace.
</p>

<p align="center">
  <a href="https://pub.dev/packages/fanny">
    <img src="https://img.shields.io/pub/v/fanny.svg" alt="pub package" />
  </a>
  <a href="https://github.com/lovemydocs/fanny/actions/workflows/ci.yml">
    <img src="https://github.com/lovemydocs/fanny/actions/workflows/ci.yml/badge.svg" alt="CI" />
  </a>
  <a href="https://pub.dev/packages/fanny/score">
    <img src="https://img.shields.io/pub/points/fanny" alt="pub points" />
  </a>
  <a href="https://pub.dev/packages/fanny/score">
    <img src="https://img.shields.io/pub/likes/fanny" alt="pub likes" />
  </a>
  <a href="https://flutter.dev">
    <img src="https://img.shields.io/badge/Flutter-%3E%3D3.32.0-02569B?logo=flutter" alt="Flutter SDK" />
  </a>
  <a href="https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp">
    <img src="https://img.shields.io/badge/MCP-fanny__mcp-6E56CF" alt="MCP server: fanny_mcp" />
  </a>
  <a href="https://opensource.org/licenses/MIT">
    <img src="https://img.shields.io/badge/license-MIT-green.svg" alt="license" />
  </a>
</p>

<p align="center">
  <a href="https://lovemydocs.github.io/fanny/"><strong>Live demo</strong></a>
  — Tap <strong>Automations</strong>, then <strong>Run All</strong> for the whole
  catalog, or pick <strong>Finish job</strong> and tap <strong>Run</strong> for the
  one below: sign-in, drag, scroll, <code>$vars</code>, dialog.
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny_demo.gif?v=1.6.0" alt="Fanny demo" />
</p>

> [!TIP]
> **Let your AI agent explore the live app.** With
> [`fanny_mcp`](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp),
> Copilot, Cursor or Claude Code can read the screen over MCP. The bridge is
> read-only by default; add `--allow-mutations` to let it tap and run flows.
> Nothing extra ships in your app.
> [How it works](#drive-the-app-from-an-ai-agent-mcp).

> We run Fanny in production on our own Flutter apps — iOS, Android and Web,
> 30 countries, several languages. We wrote it because every other route we
> tried cost more to maintain than it ever saved us.

**QA** writes a flow as JSON and fixes a broken one in a text editor — no Dart,
no test project. A bundled catalog picks the fix up on the next build; a
[catalog served from a URL](https://github.com/lovemydocs/fanny/blob/main/doc/host-hooks.md#flows-from-a-url)
picks it up on the next run. **Developers** get a bug report that names the
failing step and what was on screen — and, once your HTTP client is wired to
`FlowTraffic`, the request the step sent. **Whoever signs off a release** can
run the catalog on the build they already have, from a menu inside the app.

## At a glance

- **Write the flow as JSON; the HUD runs it in the live app.** Taps, text,
  gestures, waits, dialogs — and your own steps in the same flow, so one run
  can seed data, tap through a screen and check what your API returned,
  passing values along. Keep the JSON in
  [`assets/dev_flows/`](#quick-start) or
  [serve it from a URL](https://github.com/lovemydocs/fanny/blob/main/doc/host-hooks.md#flows-from-a-url).
- **Or let AI write it.** Describe the journey in plain words. The package
  ships [four skills](https://github.com/lovemydocs/fanny/blob/main/doc/skills.md) for the agent in your editor, and a
  [prompt](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-prompt.md) for any chat model you already pay for.
  You can also record one by tapping through the app.
  [All the routes](#write-a-flow-with-ai).
- **Or hand the running app to an AI agent.** The
  [`fanny_mcp`](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp)
  companion lets Copilot, Cursor or Claude Code explore the live screen, tap,
  run a flow and read its report over MCP. It is read-only until you allow
  more, and works over loopback only.
  [Drive the app from an AI agent](#drive-the-app-from-an-ai-agent-mcp).
- **It finds *your* components, not just Material ones.** Host hooks teach it
  your buttons, dialogs and loaders, so a flow reads like your app.
- **Evidence a developer can act on**: the step that failed, what was on
  screen, a screenshot, and every request the step made as a `curl` you can
  paste into a terminal. Export the run as Cucumber HTML and read it without
  the device it failed on.
  [How](https://github.com/lovemydocs/fanny/blob/main/doc/reports.md).
- **The same flows gate a build.** A widget test drives your catalog under
  `flutter test` and exits non-zero on a failed step — no device, no driver.
  [In your pipeline](#in-your-pipeline).

**This page** — [Why Fanny](#why-fanny) · [Install](#install) ·
[Quick start](#quick-start) · [**Write a flow with AI**](#write-a-flow-with-ai) ·
[**AI agent over MCP**](#drive-the-app-from-an-ai-agent-mcp) ·
[In your pipeline](#in-your-pipeline) · [Documentation](#documentation) ·
[What it does not do](#what-it-does-not-do) ·
[Example](#example) · [Versioning and support](#versioning-and-support)

## Why Fanny

**The problem was never writing the tests. It was keeping them.** We tried the
usual routes — `integration_test`, Patrol, external runners — and on paper
they worked. Then the app moved, as apps do. Every redesign broke a round of
finders, and fixing them meant a developer, a test project and a build. With
no dedicated automation engineer, that bill comes due every sprint until the
suite quietly stops being run. A suite nobody runs is worse than no suite:
it still costs, and it protects nothing.

So we moved the flows inside the app:

- **A flow is a JSON file**, not code. A changed key is a one-line edit, on
  the flow that broke, by whoever found it — no Dart, no test target to
  rebuild. It reaches the app with the next build, or straight away if the
  catalog is served from a URL or pasted into the HUD.
- **Anyone with the build can run one.** QA on a phone, a PM checking a
  release candidate, a support engineer reproducing a ticket — a HUD inside
  the app, not a command line.
- **The flows can live on a server.** Point Fanny at a URL and the catalog is
  fixable without shipping a release at all, bundled and remote flows side by
  side in the same list.
- **Nothing to install, anywhere.** One dependency, the Flutter SDK. No CLI on
  every machine, no second project, no code generation, no native setup.
- **And the same flows gate the build.** A widget test drives the catalog
  under `flutter test`, on an ordinary runner, and exits non-zero on a failed
  step. The example's 18 flows take about ten seconds.
  [In your pipeline](#in-your-pipeline).

When a step does fail, Fanny says which finder missed, what it saw instead,
and what was on screen — and exports the run as a
[Cucumber report with screenshots](https://github.com/lovemydocs/fanny/blob/main/doc/reports.md)
that a developer can read without the device it failed on.

**We are not claiming this replaces a device farm.** Fanny drives the widget
tree, so platform channels, permission dialogs and native views are out of
reach — [what it does not do](#what-it-does-not-do) is explicit about it. What
it replaces is the cost of owning a suite: the part where you need a flow
today, from the screen in front of you, and need it to still work next month.

| | Fanny | `integration_test` / Patrol | Maestro |
| --- | --- | --- | --- |
| Where it runs | Inside the app, same isolate, live widget tree | Test isolate, driven from a test target | Outside the app, driving the device |
| How a flow is written | JSON — by hand, from a model, or recorded in-app; bundled with the app or fetched from a URL | Dart test code | YAML flows |
| Who can run one | Anyone with the build: dev, QA, PM, release manager — and `flutter test` in CI | CI, and whoever runs the suite locally | CI, or someone with the CLI |
| Your design system | Host hooks teach it your components (`registerWidgetType`, dialog builder, …) | Finders written in the test | Accessibility / view IDs |
| UI + app/API steps | One flow does both: tap through a screen, then call your own code or API in the next step, passing values along | Separate layers | UI-focused |
| When a step fails | The HUD names the finder that missed, the candidates it saw, and the screen outline | Stack trace and logs | Logs, screenshots, video |
| When the UI changes | Edit one step in a JSON file — the person who found it can fix it | Fix finders in Dart, rebuild the test target | Edit the YAML, re-run the CLI |
| What you add to the project | One dependency and a folder of JSON | A test target, a driver, and the tool's native setup | A CLI on every machine and in CI |
| Where it fits | Authoring, iteration, repro, a smoke run from a debug menu, the same flows as a `flutter test` gate | Gated CI regression on a device | Black-box E2E, multi-app journeys |

All three are worth having. Fanny is the one whose upkeep is a JSON edit
rather than a Dart change, which is why ours is the suite still being run. The
package is named after Fanny, our team's QA engineer.

## Install

```yaml
dependencies:
  fanny: ^1.6.0
```

It belongs in `dependencies`, not `dev_dependencies`: the runner is a page
of your app, not a test. Keep it out of production builds the way you
already gate a debug menu — `kDebugMode`, a flavor, or a dev-only entry
point.

Nothing else to add: the only dependency is the Flutter SDK, and there is
no `flutter_bloc` and no code generation.

## Quick start

Fanny is a dev tool you bolt onto an app you already have. Your widget tree
does not change: two calls, an asset folder and one page push, about ten
minutes. The [full quick start](https://github.com/lovemydocs/fanny/blob/main/doc/quickstart.md) has the same steps with
everything they imply.

**1. Register the `ui.*` actions** once, at startup:

```dart
import 'package:fanny/fanny.dart';

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  runApp(const MyApp());
}
```

**2. Declare the catalog folder.** Fanny reads every `*.json` under
`assets/dev_flows/`, so create it and list it in `pubspec.yaml`:

```yaml
flutter:
  assets:
    - assets/dev_flows/
```

**3. Open the runner from your debug menu.** `FlowRunnerPage` is an ordinary
page — push it the way you push any other:

```dart
import 'package:flutter/foundation.dart' show kDebugMode;

// inside your debug menu's `children: [ ... ]`
if (kDebugMode)
  ListTile(
    title: const Text('Run automations'),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
    ),
  ),
```

That is the whole integration. No wrapper around `MaterialApp`, no overlay to
insert, nothing left running when the page is closed.

**4. Key the widgets you want to drive.** A step finds a widget by key, text,
type, icon or semantics label; keys are the stable choice, because they
survive copy changes and translations. Key the screen you are automating now,
not the whole app — with that screen in front of you, open Fanny and tap
**Copy screen outline** to get every key, text and label on it.

**5. Write the first flow.** Save this as `assets/dev_flows/smoke.json`:

```json
{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "sign_in",
      "name": "Sign in",
      "layer": "ui",
      "steps": [
        {
          "id": "email",
          "action": "ui.enterText",
          "params": { "key": "emailField", "text": "ada@field.test" }
        },
        { "id": "submit", "action": "ui.tap", "params": { "key": "signInButton" } },
        {
          "id": "landed",
          "action": "ui.waitFor",
          "params": { "key": "homeTitle", "visible": true }
        }
      ]
    }
  ]
}
```

Restart the app — a new asset file is picked up by a build, not by hot
reload — then open the runner, pick the flow and press **Run**. Switch the
pace to **Follow** to watch each step highlight before it fires — with the
[ghost finger and live step captions](https://github.com/lovemydocs/fanny/blob/main/doc/field-desk-demo.md#ghost-finger-and-live-hud-captions)
on by default (`UiFlowConfig.showGhostFinger`). When a step fails, the HUD
names the finder that missed, lists the candidates it did see, and shows the
screen outline at that moment.

Point your HTTP client at `FlowTraffic.capture` — a `BaseClient` that forwards
and records, 40 lines in [the example](https://github.com/lovemydocs/fanny/blob/main/example/lib/data/recording_client.dart)
— and each step also carries the calls it made, as commands you can replay
outside the app:

```bash
curl -X POST 'https://api.example.com/jobs/42/finish' \
  -H 'content-type: application/json' \
  --data '{"note":"Boiler replaced"}'
```

Tap one to copy it, or copy the whole run's calls from the execution panel.
That is usually what a backend developer wants from a bug report: not a
screenshot of the failure, the request that caused it.

That is the last flow you need to type by hand. Next: what to wire for
`go_router`, a translated UI or your own design system
([what to wire next](https://github.com/lovemydocs/fanny/blob/main/doc/quickstart.md#what-to-wire-next)), and the
[shape real flows take](https://github.com/lovemydocs/fanny/blob/main/doc/quickstart.md#a-fuller-flow).

## Write a flow with AI

This is the part people tend to like most, so it is worth being concrete:
**you do not have to write the JSON yourself.** Describe the journey in
plain words and let a model turn it into a flow Fanny can run.

There are four routes. None of them asks you to integrate anything beyond one
call in your app, and they differ only in how much the model can see:

|  | [Agent in your editor](https://github.com/lovemydocs/fanny/blob/main/doc/skills.md) | [Any chat model](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-prompt.md) | [Agent + running app](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) | [Agent over MCP (`fanny_mcp`)](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp) |
| --- | --- | --- | --- | --- |
| Setup | one command, once | none | the one command, plus one call in your app | that one call, plus an `mcp.json` entry |
| Who fills the blanks | the skill, from your code | you, by hand | the skill, from your code **and** the live screen | the agent, from the live screen (and your code, with the skills) |
| Missing `ValueKey` | offers to add it | you add it | offers to add it | names it from the exact finder error |
| Checked before you restart | yes, by the linter | you check it | by the linter **and** by running the flow | by running the flow inline, then the linter |
| Sees the app on screen | no — you paste the outline | no — you paste the outline | yes, `ext.fanny.outline` | yes, one compact line per widget |
| Fixes its own failures | you paste the report back | you paste the report back | reads `ext.fanny.report` itself | reads the report and its `selectorRepair` patch |
| Works with | Claude Code, Cursor, Copilot, Codex, … | Claude, ChatGPT, Gemini, Grok, Copilot, local | any agent that can reach the Dart VM Service | any MCP client: Copilot, Cursor, Claude Code, Windsurf, … |

Why any of them beats recording a session: a recording only knows what your
finger touched. A model can use a `ValueKey` straight from your code, call
your own `app.*` handler for setup, reuse a fragment with `ui.runFlow`, and
add an `expect` so the step actually asserts something.

**The skills ship inside the package**, so installing them is one command and
no file copying:

```sh
dart run fanny:fanny_skill --install
```

| Skill | Ask it for |
| --- | --- |
| [`fanny-flow`](https://github.com/lovemydocs/fanny/tree/main/skills/fanny-flow) | A flow: write one, extend one, or fix a step from a failure report |
| [`fanny-setup`](https://github.com/lovemydocs/fanny/tree/main/skills/fanny-setup) | Wiring Fanny into an app, or repairing a wiring that is already there |
| [`fanny-host-hooks`](https://github.com/lovemydocs/fanny/tree/main/skills/fanny-host-hooks) | Teaching Fanny your design system when a step cannot reach a widget |
| [`fanny-migrate`](https://github.com/lovemydocs/fanny/tree/main/skills/fanny-migrate) | Porting an `integration_test`, Patrol or Maestro suite into flows |

Then ask for a flow the way you would ask a colleague: *add a Fanny flow that
signs in and archives the inbox*. The skill reads your `ValueKey`s, your
registered types and your `app.*` handlers out of the source, writes the
catalog, and runs the linter before handing it back — see
[`doc/skills.md`](https://github.com/lovemydocs/fanny/blob/main/doc/skills.md) for the other agents it installs into, and
[`doc/ai-flow-examples.md`](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-examples.md) for four journeys end to
end, including a step that misses and gets fixed.

**With no agent at all**, paste [one prompt](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-prompt.md) into the
chat you already have open, with the screen outline under it. Nothing to
integrate: no plugin, no API key, no "AI mode" in the package, and this route
needs no MCP server either.
`dart run fanny:fanny_context` fills the prompt's blanks from your source, and
`dart run fanny:fanny_lint assets/dev_flows` checks the reply before you
restart.

**With the [service surface](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) registered**, the loop
closes: the agent reads the live screen, starts the flow, reads the failure
and fixes it without a person in the middle.

### Connect an AI agent over MCP

Prefer a standard MCP client to wiring the VM Service by hand? See
[Drive the app from an AI agent](#drive-the-app-from-an-ai-agent-mcp).

## Drive the app from an AI agent (MCP)

[**`fanny_mcp`**](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp)
is Fanny's companion package. It turns the
[service surface](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md)
into a standard [MCP](https://modelcontextprotocol.io) server, so Copilot,
Cursor, Claude Code or any MCP client can work on the app you already have
running, the same way your QA team does. It runs as a **separate executable**:
Fanny keeps its zero-dependency footprint, and nothing from `fanny_mcp` ships
in your build.

**What an agent can do with it**

- **See the screen.** `fanny_outline` returns one compact line per widget,
  such as `type=AppButton text="Sign in" key=signInButton`, instead of raw
  JSON, so it costs far fewer tokens.
- **Act, and wait for the UI to settle.** `fanny_step` runs one `ui.*` action
  and returns a *stable* snapshot of the screen that follows, so the agent does
  not guess when an animation or navigation has finished.
- **Write a flow and prove it.** `fanny_run` runs the JSON the agent just drafted
  inline, and `fanny_report` says which step passed. Only a flow that ran
  green reaches `assets/dev_flows/`.
- **Fix a broken flow.** A failed step keeps its exact finder error (`exists=0`
  vs. ambiguous) and the deterministic
  [`selectorRepair`](https://github.com/lovemydocs/fanny/blob/main/doc/selector-repair.md)
  patch, so the agent repairs the selector instead of guessing. In the HUD,
  **Apply & rerun** applies that suggestion to a session copy of the flow.
- **Check a release.** It can run the **Run All** catalog, capture screenshots
  with `fanny_shot`, and start or stop a recording.

**Try it in three steps**

1. Register the surface next to your other Fanny wiring with
   `registerFannyServiceExtensions();`.
2. Run the app and write its VM Service URI to a file the bridge rereads on
   every restart:
   `flutter run --vmservice-out-file=.fanny-vm-uri`. Add `.fanny-vm-uri` to
   your `.gitignore`, because it holds the local VM Service token.
3. Use Dart **3.8 or newer**. From the repository root, resolve the bridge's
   dependencies once with `cd packages/fanny_mcp && dart pub get`. Then
   register the server with your agent. For Copilot in VS Code, put this in
   `.vscode/mcp.json`:

   ```json
   {
     "servers": {
       "fanny": {
         "type": "stdio",
         "command": "dart",
         "args": [
           "run",
           "bin/fanny_mcp.dart",
           "--vm-service-uri-file",
           "${workspaceFolder}/example/.fanny-vm-uri"
         ],
         "cwd": "${workspaceFolder}/packages/fanny_mcp"
       }
     }
   }
   ```

   Then ask: *"Use `fanny_ping` and tell me which actions and flows the app has."*

**Safe by default.** The bridge starts **read-only**: it can inspect, but it
cannot tap, type or run flows until you add `--allow-mutations`. `fanny_ping`
tells the agent which mode it is in and how to change it. It only connects to
a loopback VM Service, it opens no port, and it sends nothing to the cloud.

The [`fanny_mcp` README](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp)
has the setup for Cursor, Claude Code and other clients, every tool and
option, troubleshooting, and **eight recipes on the example app**:
- [Write and validate a flow](https://github.com/lovemydocs/fanny/blob/main/packages/fanny_mcp/README.md#3-write-a-new-flow-and-validate-it)
- explore the app
- sign in by prompt
- diagnose a failure
- Run All
- record and polish a flow
- review screenshots
- read-only mode

## In your pipeline

The flows you wrote for the HUD gate a build as they are. `FlowRunnerCubit` is
the whole run loop and imports neither Material nor the Overlay — the HUD
watches it, it does not drive it — so a widget test runs the same catalog the
**Run All** button runs. No device, no driver process, no second project.

One command writes that test into your own `test/` folder:

```sh
dart run fanny:fanny_gate --install \
  --import package:my_app/main.dart --app "const MyApp()" --wiring "wireFanny()"
```

The file is yours from then on — plain `flutter_test`, no Fanny internals —
and it is the part a widget test gets wrong by default. Its shape:

```dart
// test/flow_gate_test.dart
setUpAll(() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  wireFanny();                                // your handlers, hooks and config
  UiFlowConfig.pace.value = UiFlowPace.fast;  // Follow never finishes in a test
  flows = (await FlowCatalogLoader.load()).flows;  // outside the fake clock
});

testWidgets('every flow passes', (tester) async {
  for (final flow in flows.where((f) => !f.excludeFromRunAll)) {
    await tester.pumpWidget(const MyApp());
    final cubit = FlowRunnerCubit();
    final run = cubit.runFlow(flow);
    await pumpUntilTerminal(tester, cubit);   // the pump loop: `_runToEnd`
    await run;
    expect(cubit.state, isA<FlowRunnerStateFlowCompleted>());
  }
});
```

From there it is a test like any other test, next to the lint that checks the
catalogs themselves:

```yaml
- uses: subosito/flutter-action@v2
  with: { channel: stable, cache: true }
- run: flutter pub get
- run: dart run fanny:fanny_lint assets/dev_flows
- run: flutter test
```

A broken step fails the job and names itself, in the same words the HUD uses:

```
  run  9/13 ui.assertAbove {key: jobBoilerX, thanKey: jobGutters, timeoutSeconds: 15}
  FAIL 9: TimeoutException after 0:00:15.000000: Timed out after 15s waiting
          for key=jobBoilerX (exists=0, visible=0, needed exists index 0,
          nearMiss=no match)
FAIL find_job (8 steps, 15s)
Exit code 1
```

This repo runs it on itself: [`example/test/flow_gate_test.dart`](https://github.com/lovemydocs/fanny/blob/main/example/test/flow_gate_test.dart)
drives 18 flows in about ten seconds, on every pull request, and CI also
compiles and runs the generator's own output. Four things the host wires —
reachable wiring, `UiFlowPace.fast`, frames pumped on a real-time budget, and
a stub for anything that leaves the process — are in
[Run your flows in CI](https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md)
with the reason each one is there. `--install` does the first three; the
fourth it leaves as a marked `TODO`, because only you know what your app
talks to.

A widget test's clock is fake, which is what buys that speed. For the
behaviours that need a frame the engine actually painted, run the same catalog
on a real build: [`tool/device_gate.dart`](https://github.com/lovemydocs/fanny/blob/main/tool/device_gate.dart)
drives it through the
[service surface](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md)
against a running app — `flutter run`, no driver process, no test target —
and exits non-zero with the failed step named. This repo runs that nightly in
a real browser. What neither route gives you is platform channels: see
[what it does not do](#what-it-does-not-do).

## Documentation

[`doc/`](https://github.com/lovemydocs/fanny/tree/main/doc) has the long form of everything above.

| Page | What it covers |
| --- | --- |
| [Quick start](https://github.com/lovemydocs/fanny/blob/main/doc/quickstart.md) | The five steps in full, what to wire next, a fuller flow |
| [Field desk demo](https://github.com/lovemydocs/fanny/blob/main/doc/field-desk-demo.md) | Ghost finger / HUD captions, **Watch Fanny work**, and **Break the app** |
| [Skills](https://github.com/lovemydocs/fanny/blob/main/doc/skills.md) | The four bundled skills and how to install them |
| [Write a flow with an AI model](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-prompt.md) | The prompt, filling its blanks, what to check before you save |
| [Worked examples](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-examples.md) | Four journeys end to end |
| [Record a flow](https://github.com/lovemydocs/fanny/blob/main/doc/recording.md) | Tap through the app instead of describing it, then hand it to a model |
| [Finder inspector](https://github.com/lovemydocs/fanny/blob/main/doc/finder-inspector.md) | HUD loupe: tap a widget, read finders, copy `ui.tap` / `ui.waitFor` / `ui.readText` |
| [Flow reference](https://github.com/lovemydocs/fanny/blob/main/doc/reference.md) | Every `ui.*` action, finders, `require` / `expect`, evidence, `$` interpolation, and the 21 lint rules |
| [Host hooks](https://github.com/lovemydocs/fanny/blob/main/doc/host-hooks.md) | Your design system: widget types, dialogs, loaders, translations, a host catalog, the HTTP interceptor |
| [Cucumber reports](https://github.com/lovemydocs/fanny/blob/main/doc/reports.md) | Export a run with failure screenshots and the calls each step made, and read it as HTML |
| [Let a tool drive the build](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) | The `ext.fanny.*` methods an agent drives |
| [`fanny_mcp`](https://github.com/lovemydocs/fanny/tree/main/packages/fanny_mcp) | The MCP companion: agent setup, tools, safety, and eight recipes on the example app |
| [Run your flows in CI](https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md) | Driving the catalog from `flutter test`, and what a gate does not cover |

## What it does not do

Fanny lives inside your Flutter app. The first three limits come straight from
that and are not on a roadmap to change; the rest are worth reading before you
count on them.

- **Anything outside the Flutter tree.** OS permission prompts, native share
  sheets, the system keyboard's own chrome, notifications — Fanny cannot see
  or tap them. `ui.hideKeyboard` unfocuses the field; it does not touch the
  platform UI.
- **Platform views.** A WebView or a native map renders outside the widget
  tree; Fanny can tap *around* it, not inside it.
- **More than one app.** No app switching, no deep-link journeys that leave
  the build and come back.
- **A device matrix.** The flows gate a build under `flutter test` and run on
  a real build through the service surface
  ([in your pipeline](#in-your-pipeline)), but Fanny does not provision
  devices, OS versions or screen sizes. For a matrix, and for the native
  surfaces above, keep `integration_test`, Patrol or Maestro — they answer a
  different question, and the flows you write here are no obstacle to running
  them too.
- **Layout audits outside debug.** Flutter reports overflow from inside an
  `assert`, so `ui.auditScreen` comes back `overflowCount: 0` in profile and
  release even on a screen that overflows. Trust a green audit in debug only.
- **Video.** Evidence is a small PNG per step plus the screen outline;
  `ext.fanny.shot` is a still of the live frame, not a recording.

## Example

The [`example/`](https://github.com/lovemydocs/fanny/tree/main/example) app is **Field desk**, a small field-service app
with a responsive shell, a dashboard, the Open/Done board, job detail,
scheduling, an inbox and settings. It ships its own design system, so it
wires every host hook a real app needs — `registerWidgetType` per button
variant, `buttonTapResolver`, `enabledTest`, `loaderTest`, `iconResolver`,
`dialogTypeNames` so a flow can name its dialog, `UiTextResolver.lookup` in
English and Spanish, and `FannyAssets.extraCatalog` for the **Host** badge.

Around 20 flows cover the surface: `repeat`, `retry`, `continueOnFail`,
`alwaysRun` cleanup, `when.platform` / `when.visible`, `ui.auditScreen`,
finders by `icon` / `label` / `below`, and `$today+2d` / `$timestamp`.
Settings has an **automation lab** (broken layout, flaky sync, offline, host
catalog) so the failure paths are reproducible on demand.

The live demo also offers two one-tap entry points:
[**Watch Fanny work**](https://github.com/lovemydocs/fanny/blob/main/doc/field-desk-demo.md#watch-fanny-work)
(Run all in Follow) and
[**Break the app**](https://github.com/lovemydocs/fanny/blob/main/doc/field-desk-demo.md#break-the-app)
(the failure lab, without digging into Settings).

```bash
cd example && flutter run -d chrome
```

Or watch it without cloning: the [live demo](https://lovemydocs.github.io/fanny/)
opens Field desk with Follow pace, the ghost finger, and those quick starts.

## Versioning and support

Fanny follows [semver](https://semver.org). From **1.0.0** the public API —
`FlowRunnerPage`, the `UiDriver` host hooks, `UiFlowConfig`, `FannyAssets`,
the `ui.*` action set and the flow JSON schema — is stable: new actions and
parameters arrive in minor releases, and anything that would break an
existing catalog waits for the next major. Every release is listed in the
[changelog](https://github.com/lovemydocs/fanny/blob/main/CHANGELOG.md).

It is not a side project we might drop: Fanny is the automation tool for
our own production Flutter apps on iOS, Android and Web, so it keeps
getting fixed as those apps move. Each release is tested against the
current stable Flutter (minimum `3.32.0`).

Found a bug, or a flow that cannot express what you need?
[Open an issue](https://github.com/lovemydocs/fanny/issues) — a failing
step's report (**Copy failure report** in the HUD) is usually all we need
to reproduce it. Pull requests are welcome; see
[CONTRIBUTING.md](https://github.com/lovemydocs/fanny/blob/main/CONTRIBUTING.md).

## Try it, then read on

The fastest way to judge Fanny is to watch it drive an app: open the
[live demo](https://lovemydocs.github.io/fanny/) and run **Finish job** in
Follow pace. Then add the dependency, follow the [Quick start](#quick-start),
and tell us how it went in an
[issue](https://github.com/lovemydocs/fanny/issues) — we read them.

- [Documentation](https://github.com/lovemydocs/fanny/tree/main/doc) · [API reference](https://pub.dev/documentation/fanny/latest/)
- [Flow JSON Schema](https://github.com/lovemydocs/fanny/blob/main/schema/fanny-flow.schema.json)
- [Example app](https://github.com/lovemydocs/fanny/tree/main/example) · [Changelog](https://github.com/lovemydocs/fanny/blob/main/CHANGELOG.md)
- [Issues](https://github.com/lovemydocs/fanny/issues) · [Contributing](https://github.com/lovemydocs/fanny/blob/main/CONTRIBUTING.md)
