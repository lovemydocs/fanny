<p align="center">
  <a href="https://github.com/lovemydocs/fanny">
    <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny-banner.png?v=1.1.0" alt="Fanny" />
  </a>
</p>

<p align="center">
  In-app JSON flow runner for Flutter. A small HUD drives the
  <strong>live</strong> widget tree — taps, text, dialogs, waits —
  without a separate driver process. Share what happened with
  <a href="#cucumber-messages"><strong>Cucumber reports with screenshots</strong></a>.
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
  <a href="https://opensource.org/licenses/MIT">
    <img src="https://img.shields.io/badge/license-MIT-green.svg" alt="license" />
  </a>
</p>

<p align="center">
  <a href="https://lovemydocs.github.io/fanny/"><strong>Live demo</strong></a>
  — Open <strong>Run automations</strong> → run <strong>Finish job</strong> (Follow pace):
  sign-in, drag, scroll, <code>$vars</code>, dialog.
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny_demo.gif?v=1.1.0" alt="Fanny demo" />
</p>

## At a glance

- **Fanny is the framework; the flows are yours.** The package brings the
  runner, the HUD and the `ui.*` steps. A flow is just JSON under
  `assets/dev_flows/`, so you can write one by hand, record it in the app,
  or **ask an AI model to write it for you** — Claude, ChatGPT, Gemini,
  Grok, Copilot, whichever you already use.
  [See how](#write-a-flow-with-an-ai-model).
- **A HUD drives the live widget tree** in the same isolate: taps, text,
  gestures, waits, dialogs. No driver process.
- **Host hooks teach it your design system**, so steps find *your* buttons,
  dialogs and loaders, not just Material ones.
- **UI and app/API steps in one flow**: `ui.tap` next to your own
  `app.seedInbox`, sharing extracted values.
- **Cucumber reports for QA and bug triage**: export one flow or a batch
  with step results and screenshots of failures. Review it as HTML without
  the original device or another run.
  [Export a report](#export-one-flow-or-a-batch) ·
  [Try the failure demo](#try-an-intentional-failure).
- **One dependency: the Flutter SDK.** No code generation, no test target.

**Contents** — [Why Fanny](#why-fanny) · [Install](#install) ·
[Quick start](#quick-start) · [Write a flow with an AI model](#write-a-flow-with-an-ai-model) ·
[Record a flow](#record-a-flow) · [UI actions](#ui-actions) ·
[Find widgets](#find-widgets) · [Assertions](#assertions) ·
[Evidence](#evidence) · [Cucumber reports](#cucumber-messages) ·
[Interpolation](#parameter-interpolation) ·
[Host hooks](#host-hooks) · [What it does not do](#what-it-does-not-do) ·
[Example](#example) · [Versioning and support](#versioning-and-support)

## Why Fanny

We built Fanny because UI automation had become the part of our process
nobody wanted to own.

We had tried the usual route — `integration_test`, Patrol, external
runners — and on paper it worked. In practice our apps kept moving, and
the suites did not move with them for free. Every design change meant a
round of broken finders. Every new screen meant a new test project
convention to learn. The flows lived next to the app instead of in it, so
keeping them green turned into a steady, invisible cost: hours that were
not going into the product, in a team with no dedicated automation
engineer. When that cost gets high enough, the suite quietly stops being
run, which is the worst outcome of all.

So we moved the flows inside the app. A flow is JSON in your assets; a HUD
drives the live widget tree. There is no driver process, no second project
to maintain and no code generation — when a widget changes you edit one
step in one JSON file, usually without leaving the screen you were looking
at. And because it runs inside a normal build, anyone can run it:
developers and QA as they work, and a release manager or a product owner
who just wants to open a build and watch the flow go through, which is
often all the checking a release needs.

The results should be just as easy to share as the flow is to run. If QA
sees a checkout failure on a device a developer doesn't have, a
[Cucumber report](#cucumber-messages) can show which step failed, what came
before it, and what was actually on screen. The developer can open the
HTML report from the bug ticket without reproducing the failure first.

None of this replaces a gated CI pipeline, and it is not meant to. Those
tools are good at what they do, and they stay in our pipelines.
Fanny covers the other half of the job — the part where you need a flow
today, from the screen in front of you, without starting a project to
hold it.

| | Fanny | `integration_test` / Patrol | Maestro |
| --- | --- | --- | --- |
| Where it runs | Inside the app, same isolate, live widget tree | Test isolate, driven from a test target | Outside the app, driving the device |
| How a flow is written | JSON in your assets — by hand, from a model, or recorded in-app | Dart test code | YAML flows |
| Who can run one | Anyone with the build: dev, QA, PM, release manager | CI, and whoever runs the suite locally | CI, or someone with the CLI |
| Your design system | Host hooks teach it your components (`registerWidgetType`, dialog builder, …) | Finders written in the test | Accessibility / view IDs |
| UI + app/API steps | One runner: `ui.*` and `app.*` in the same flow | Separate layers | UI-focused |
| When a step fails | The HUD names the finder that missed, the candidates it saw, and the screen outline | Stack trace and logs | Logs, screenshots, video |
| Where it fits | Authoring, iteration, repro, a smoke run from a debug menu | Gated CI regression | Black-box E2E, multi-app journeys |

We run it on our own production Flutter apps for iOS, Android and Web,
across 30 countries and several languages. The package is named after
Fanny, our team's QA engineer.

## Install

```yaml
dependencies:
  fanny: ^1.1.0
```

It belongs in `dependencies`, not `dev_dependencies`: the runner is a page
of your app, not a test. Keep it out of production builds the way you
already gate a debug menu — `kDebugMode`, a flavor, or a dev-only entry
point.

Nothing else to add: the only dependency is the Flutter SDK, and there is
no `flutter_bloc` and no code generation.

## Quick start

Fanny is a dev tool you bolt onto an app you already have. Your widget tree
does not change: you register the `ui.*` actions, drop a JSON file in an
asset folder, and push one page from your debug menu. Five steps, about ten
minutes.

### 1. Register the UI actions

`registerFannyUiHandlers` teaches the registry every `ui.*` step
(`ui.tap`, `ui.enterText`, `ui.waitFor`, `ui.drag`, …). Call it once:

```dart
import 'package:fanny/fanny.dart';

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  runApp(const MyApp());
}
```

### 2. Declare the catalog folder

Fanny reads every `*.json` under `assets/dev_flows/`. Create the folder and
list it in `pubspec.yaml`:

```yaml
flutter:
  assets:
    - assets/dev_flows/
```

Need a second folder? `FannyAssets.prefixes.add('assets/qa_flows/');`

### 3. Open the runner from your debug menu

`FlowRunnerPage` is an ordinary page — push it the way you push any other:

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

That is the whole integration. No wrapper around `MaterialApp`, no overlay
to insert, nothing left running when the page is closed. To start a flow,
Fanny pops its own page, floats a HUD over your live screens, drives them,
and pushes itself back when the run ends.

### 4. Key the widgets you want to drive

A step finds a widget by key, text, type, icon, or semantics label. Keys are
the stable choice: they survive copy changes and translations.

```dart
TextField(key: const ValueKey('emailField'), …)
FilledButton(key: const ValueKey('signInButton'), …)
```

You do not have to key everything up front — key the screen you are
automating now. With that screen in front of you, open Fanny and tap
**Copy screen outline**: it copies every key, text, and label currently on
it, ready to paste into a flow or into the model prompt below. To leave
Fanny without copying, choose **Back to app**. Both
actions remain available after a flow finishes.

### 5. Write the first flow

Save this as `assets/dev_flows/smoke.json`:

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
        {
          "id": "password",
          "action": "ui.enterText",
          "params": { "key": "passwordField", "text": "field-note" }
        },
        {
          "id": "submit",
          "action": "ui.tap",
          "params": { "key": "signInButton" }
        },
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
pace to **Follow** to watch each step highlight before it fires.

`layer: "ui"` marks a flow as one that drives the live tree, which is how
the list shows the **UI** badge and filter (Fanny also infers it from any
`ui.*` step, but say it explicitly). The `$schema` line is optional and
pays for itself: editors then autocomplete actions, parameters, and
finders as you type.

When a step fails, the HUD names the finder that missed, lists the
candidates it did see, and shows the screen outline at that moment. Fix
that one step and run again.

### What to wire next

Each row is optional and independent — add one when you hit the need.

| You have | Add this |
| --- | --- |
| Setup a flow needs (seed data, a token, a reset) | `FlowHandlerRegistry.instance.register('app.reset', (params) async => {'ok': true})`, then call it as an `app.reset` step |
| `go_router`, nested navigators, or a shell Fanny cannot `pop` | `UiFlowConfig.configure(leaveRunnerShell: …, reopenFannyFlow: …, resetToHome: …)` |
| Your own design system (buttons, dialogs, loaders) | [Host hooks](#host-hooks): `registerWidgetType`, `buttonTapResolver`, `enabledTest`, `loaderTest` |
| A translated UI | `UiTextResolver.lookup`, so `{"l10n": "action.save"}` resolves in every locale |
| Flows that must not run unattended in **Run All** | `"excludeFromRunAll": true` on the flow |

Without any of those, Fanny still works: it falls back to `Navigator.pop` /
`Navigator.push` around the run, and to Material finders for Material
widgets.

### A fuller flow

Once the first one is green, this is the shape real flows take — extract a
value, drag, scroll, type it back, confirm a dialog, assert the result
(plain Material widgets; the app in `example/` registers its own
design-system types instead):

```json
{
  "flows": [
    {
      "id": "close_job",
      "name": "Close job",
      "layer": "ui",
      "steps": [
        {
          "id": "suggest",
          "action": "app.suggest",
          "extract": { "title": "title" }
        },
        {
          "id": "drag_boiler",
          "action": "ui.drag",
          "params": {
            "fromKey": "jobBoiler",
            "toKey": "laneDone",
            "placement": "center"
          }
        },
        {
          "id": "scroll_note",
          "action": "ui.scrollUntilVisible",
          "params": { "key": "noteField", "direction": "down" }
        },
        {
          "id": "enter_note",
          "action": "ui.enterText",
          "params": { "key": "noteField", "text": "$vars.title" }
        },
        {
          "id": "tap_done",
          "action": "ui.tap",
          "params": { "key": "doneButton" }
        },
        {
          "id": "confirm_done",
          "action": "ui.confirmDialog",
          "params": {
            "dialogType": "AlertDialog",
            "primaryType": "FilledButton",
            "button": "primary"
          }
        },
        {
          "id": "wait_done",
          "action": "ui.waitFor",
          "params": { "key": "doneLabel", "visible": true }
        }
      ]
    }
  ]
}
```

`app.suggest` is a host handler; `extract` puts its `title` into `$vars`,
and `ui.enterText` types it back two steps later.

### See a full catalog running

Open the [live demo](https://lovemydocs.github.io/fanny/) (or run
[`example/`](#example) locally), tap **Run automations** and pick **Finish
job**: it resets the board, signs in through the `sign_in` fragment, adds
two jobs with the hidden `add_job` fragment (each one a drag into the Done
lane), picks a site, types `$vars.title`, confirms an `AppDialog` and reads
back **Done: …** — in Follow pace, so you can watch every step land.

## Write a flow with an AI model

This is the part people tend to like most, so it is worth being concrete:
**you do not have to write the JSON yourself.** Describe the journey in
plain words and let a model turn it into a flow Fanny can run.

It works with whatever you already pay for — Claude, ChatGPT, Gemini,
Grok, Copilot, a local model — because there is nothing to integrate. No
plugin, no CLI, no API key, no MCP server, no "AI mode" inside the
package. Fanny runs JSON, and writing JSON from a description is exactly
what these models are good at. You paste one prompt (below) into the chat
you already have open.

Why this beats recording a session: a recording only knows what your
finger touched. A model can use a `ValueKey` straight from your code, call
your own `app.*` handler for setup, reuse a fragment with `ui.runFlow`, and
add an `expect` so the step actually asserts something — in the same
reply.

The loop takes about two minutes:

1. With the app on the screen you care about, open Fanny and tap
   **Copy screen outline**. It copies every key, text and label on that screen.
2. Paste the prompt below into the chat, fill the blanks with what you
   just copied, and say what the flow should do.
3. Save the JSON under `assets/dev_flows/` and run it — or skip the file
   entirely: copy the JSON block and tap **Paste** in the flow list, which
   keeps it for this session only.
4. If a step misses, the HUD names the finder and lists the candidates it
   saw. Paste that back into the chat and the model fixes the step.

Models get finders wrong sometimes, which is fine: the failure report is
specific enough that the second attempt almost always lands, and you never
leave the app to find out.

### Prompt

Copy the whole block into any chat. The model does not need the README
or the repo open.

````text
Write one Fanny flow catalog as JSON. A fenced json code block is fine.
No Dart, no tests, no other text.

Schema:
https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json

Shape to copy:

{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "example",
      "name": "Example",
      "layer": "ui",
      "steps": [
        {
          "id": "open",
          "name": "Open",
          "action": "ui.tap",
          "params": { "text": "Sign in" }
        }
      ]
    }
  ]
}

Rules:
1. Every flow has id, name, layer "ui", and steps. Every step has id,
   name, and action.
2. One finder per control: key (ValueKey) if given, else text (visible
   label), else label (semantics or tooltip). Add index only when that
   name matches more than once. No coordinates. No runtimeType. type
   only if it is listed under Registered types.
3. Allowed actions only: ui.tap, ui.doubleTap, ui.longPress,
   ui.enterText, ui.waitFor, ui.waitUntilGone, ui.readText,
   ui.selectOption, ui.confirmDialog, ui.confirm, ui.ask,
   ui.scrollUntilVisible, ui.drag, ui.swipe, ui.auditScreen,
   ui.assertAbove, ui.hideKeyboard, ui.back, ui.runFlow, plus any
   app.* listed below. Nothing else.
4. After ui.enterText, do not ui.tap the same text: that tap skips the
   field.
5. ui.drag needs fromKey and toKey. ui.swipe needs direction (up, down,
   left, right). ui.confirmDialog needs dialogType and primaryType.
   ui.confirm / ui.ask need message; store ui.ask with extract on value.
   ui.assertAbove needs key and thanKey.
6. Dates: $today, $today+2d, $today-1d.day. A value from an earlier
   step: extract then $vars.name.
7. require runs before the action. expect checks the result (including
   curl / curlCommands from FlowTraffic). Fields: path, equals,
   notEmpty, min, contains, message. when may use platform (ios,
   android, web, …) and/or visible / notVisible.
8. Do not add a step you cannot name with key, text, or label. Do not
   invent waits: the finder already waits.
9. If a blank says none, do not invent that kind of step.
10. If you can read the project, take keys and labels from the file. If
    you cannot, use only what is pasted below.
11. A reusable fragment is another flow with hidden true. The parent
    calls it with ui.runFlow and flowId. Inside the fragment,
    $params.name is the value the parent passed.

Fill these blanks (use none when empty):

Journey:
<what happens, in order>

Labels and ValueKeys:
<paste Screen output, or write: read the open file>

Registered types:
none

App handlers (id and what they return):
none

Fragments to call with ui.runFlow:
none
````

If the model explains instead of answering, send only: `JSON only.`

### Filled example (the Fanny demo)

Same prompt with the blanks filled for the example app. The expected
catalog is `example/assets/dev_flows/finish_job.json` plus the hidden
`sign_in` and `add_job` fragments.

````text
Write one Fanny flow catalog as JSON. A fenced json code block is fine.
No Dart, no tests, no other text.

Schema:
https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json

Shape to copy:

{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "example",
      "name": "Example",
      "layer": "ui",
      "steps": [
        {
          "id": "open",
          "name": "Open",
          "action": "ui.tap",
          "params": { "text": "Sign in" }
        }
      ]
    }
  ]
}

Rules:
1. Every flow has id, name, layer "ui", and steps. Every step has id,
   name, and action.
2. One finder per control: key (ValueKey) if given, else text (visible
   label), else label (semantics or tooltip). Add index only when that
   name matches more than once. No coordinates. No runtimeType. type
   only if it is listed under Registered types.
3. Allowed actions only: ui.tap, ui.doubleTap, ui.longPress,
   ui.enterText, ui.waitFor, ui.waitUntilGone, ui.readText,
   ui.selectOption, ui.confirmDialog, ui.confirm, ui.ask,
   ui.scrollUntilVisible, ui.drag, ui.swipe, ui.auditScreen,
   ui.assertAbove, ui.hideKeyboard, ui.back, ui.runFlow, plus any
   app.* listed below. Nothing else.
4. After ui.enterText, do not ui.tap the same text: that tap skips the
   field.
5. ui.drag needs fromKey and toKey. ui.swipe needs direction (up, down,
   left, right). ui.confirmDialog needs dialogType and primaryType.
   ui.confirm / ui.ask need message; store ui.ask with extract on value.
   ui.assertAbove needs key and thanKey.
6. Dates: $today, $today+2d, $today-1d.day. A value from an earlier
   step: extract then $vars.name.
7. require runs before the action. expect checks the result (including
   curl / curlCommands from FlowTraffic). Fields: path, equals,
   notEmpty, min, contains, message. when may use platform (ios,
   android, web, …) and/or visible / notVisible.
8. Do not add a step you cannot name with key, text, or label. Do not
   invent waits: the finder already waits.
9. If a blank says none, do not invent that kind of step.
10. If you can read the project, take keys and labels from the file. If
    you cannot, use only what is pasted below.
11. A reusable fragment is another flow with hidden true. The parent
    calls it with ui.runFlow and flowId. Inside the fragment,
    $params.name is the value the parent passed.

Fill these blanks (use none when empty):

Journey:
Reset the board (signs out). Sign in with the hidden sign_in fragment.
Ask the app for a job note and keep it. Add Boiler by running the
hidden add_job fragment. If Gutters is visible, add it the same way.
Pick Oak St in the site dropdown. Type the suggested title into the
note field. Hide the keyboard. Tap Mark done. Confirm the dialog. Wait
until the Done label is visible and read its text.

Labels and ValueKeys:
emailField, passwordField, signInButton, flowsButton, navDashboard,
navBoard, navSchedule, navInbox, navSettings, searchField, laneOpen,
laneDone, jobBoiler, jobGutters, siteField, noteField, doneButton,
doneLabel. Site option text: Oak St. Dialog: AppDialog, primary
AppPrimaryButton, secondary AppSecondaryButton.

Registered types:
AppButton, AppPrimaryButton, AppSecondaryButton, AppDialog, AppCard,
AppChip, AppField, AppNavButton.

App handlers (id and what they return):
app.resetBoard signs out and clears Done. app.suggest returns
{ "title": "Boiler follow-up" }. Use that title as $vars.title.

Fragments to call with ui.runFlow:
sign_in, hidden. Enters ada@field.test / field-note, waits for
flowsButton, taps navBoard and waits for laneOpen. add_job, hidden. The
parent passes fromKey. The fragment scrolls that key inside laneOpen
(ui.scrollUntilVisible), then ui.drag from that key to laneDone. The
parent calls it twice, with fromKey jobBoiler and jobGutters. The
Gutters call has when.visible on jobGutters.
````

### Before you save

Check the reply yourself. Do not trust the model:

1. The file starts with `$schema` and `flows`.
2. Every `action` is a `ui.*` from the list, or an `app.*` you really
   registered.
3. Every UI step has `key`, `text`, or `label`.
4. The flow `id` is renamed if it will sit next to other catalogs.

## Record a flow

If you would rather tap through the app than describe it, use
**Record**. Open the flow list and tap **Record**. Fanny leaves the
runner and a small chip stays on top of the app. Drag the chip if it
covers a control. Use the app as you normally would. **Record** is only
shown while the runner is idle.

- A tap on a button becomes `ui.tap`. A second tap on the same control
  within 300 ms becomes `ui.doubleTap`. A hold of about 500 ms becomes
  `ui.longPress`.
- A drag becomes `ui.swipe` with `direction` `up`, `down`, `left`, or
  `right`. A short drag that moves a list is a swipe too.
- Typing becomes one `ui.enterText` when you leave the field or tap
  **Stop**. If the text did not change, that step is skipped.
- The step names the control by its `ValueKey`, otherwise by the visible
  text, otherwise by the semantics label or tooltip. If that name
  matches more than one widget on screen, the step includes `index`.
- A tap on empty space is skipped. The chip then reads
  `No key, label, or text`.
- Taps inside a dialog, a menu, or above the keyboard are recorded.

Tap **Stop**. Fanny copies a catalog to the clipboard. Paste it into
`assets/dev_flows/` and rename the flow (`id` is `recorded`). If the
copy fails, the chip stays so you can retry. Add the schema line so
the editor autocompletes the pasted file:

```json
{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json"
}
```

## UI actions

`registerFannyUiHandlers` installs these `ui.*` actions:

| Action | Role |
| --- | --- |
| `ui.tap` | Tap a matched widget; after `ui.enterText`, a tap with the same `text` skips the field and prefers another match |
| `ui.waitFor` | Wait until a widget exists (optionally visible / enabled) |
| `ui.waitUntilGone` | Wait until a match disappears |
| `ui.assertAbove` | Fail unless `key` is drawn higher than `thanKey` |
| `ui.enterText` | Type into a text field |
| `ui.readText` | Read visible text under a match |
| `ui.selectOption` | Open a dropdown by `key`, then tap the item `text` |
| `ui.confirmDialog` | Wait for an app dialog (`dialogType`), tap primary or secondary |
| `ui.confirm` | Pause and ask the person Yes/No (`message`); No fails the step |
| `ui.ask` | Pause and ask the person for text (`message`); store with `extract` on `value` |
| `ui.scrollUntilVisible` | Scroll until a match is visible |
| `ui.drag` / `ui.swipe` | Pointer gestures; `ui.drag` accepts optional `placement`: `before`, `center`, or `after` |
| `ui.longPress` / `ui.doubleTap` | Extra gestures |
| `ui.auditScreen` | Report layout overflows / FlutterErrors on the current screen |
| `ui.hideKeyboard` | Unfocus the keyboard |
| `ui.back` | Pop the current route |
| `ui.runFlow` | Run another catalog flow by `flowId`; pass values with `$params` |

## Find widgets

| Param | Meaning |
| --- | --- |
| `text` | Visible text |
| `key` | `ValueKey` string |
| `type` | Widget type registered with `UiDriver.registerWidgetType` |
| `icon` | Name resolved by `UiDriver.iconResolver` |
| `label` | `Semantics.label`, or `Semantics.tooltip` when label is empty |
| `below` / `above` | Nested finder |
| `enabled` | Wait until `UiDriver.enabledTest` returns true |
| `timeoutSeconds` | Give up after this many seconds |

`confirmDialog` needs `dialogType` and `primaryType` (and `secondaryType`
when `button` is `secondary`).

## Assertions

`require` runs before the handler; `expect` runs on the step result.
Both use the same rule shape (`path`, `equals`, `notEmpty`, `min`,
`contains`, `message`):

```json
{
  "id": "wait_done",
  "name": "Wait for Done",
  "action": "ui.waitFor",
  "params": { "key": "doneLabel", "visible": true },
  "expect": [
    { "path": "status", "equals": "ok" }
  ]
}
```

## Evidence

Each UI step stores a small PNG of the live frame. Open a finished step
(or a failure) to see those frames; failures also include a **Screen**
outline (keys, texts, labels). The live HUD does not show a filmstrip.
In Fanny flow, the execution header provides **JSON** (run summary, no
screenshots), **JUnit**, and—when a host export hook is registered—
**Cucumber**.

## Cucumber Messages

**Use Cucumber when a pass/fail result isn't enough.** For example, "the
payment screen never appeared" tells the developer what was missing. A
screenshot showing a sign-in prompt instead tells them what to investigate.
Use JSON for a quick text summary or JUnit for tools that consume XML test
results. Use Cucumber to share step results, failure messages, and
screenshots in one report.

Fanny exports [Cucumber Messages](https://github.com/cucumber/messages) as
`.ndjson`. It generates one feature and scenario per flow and includes
the available before/after PNGs for **failed or blocked** steps. Passing
steps' screenshots stay out of the export. The report describes the
original Fanny run; you do not need to write Gherkin or rerun anything in
Cucumber.

### Export one flow or a batch

| What to export | Where to find it |
| --- | --- |
| One flow | In the finished HUD, open **View results**, then choose **Cucumber** in the flow's execution header. |
| Flows with results in the current list | Use **Export Cucumber (N)** below the flow list. It respects the active filters, not the **Run All** checkboxes. |
| The batch you just ran | Choose **Export Cucumber** in the **Run All** summary. |

Closing the HUD does not discard the result. `FlowRunArchive` keeps the
latest run or UI batch in memory, screenshots included, so you can reopen
Fanny flow and export it. Save the report before another run replaces it;
`FlowRunArchive.clear()` also drops it.

### Enable export in your app

Register `UiFlowConfig.exportRunFile` to show the Cucumber actions. The
host decides where the file goes: disk, share sheet, or an upload. Without
the hook, **JSON**, **JUnit**, and the other clipboard reports still work.

```dart
UiFlowConfig.configure(
  exportRunFile: (fileName, bytes) async {
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)]);
  },
);
```

`FlowCucumberReport.forRun` and `.forBatch` are also public for hosts
that want to generate the NDJSON programmatically.

### Read the report in a browser

With Node.js 22 or later, run this once in a scratch directory to install
the [Cucumber HTML Formatter](https://github.com/cucumber/html-formatter)
and its NDJSON reader:

```sh
npm install @cucumber/html-formatter@25.0.1 @cucumber/message-streams@5.0.1
```

From the same directory, replace `your-run.ndjson` with the exported file
path, then open `report.html` in a browser:

```sh
node --input-type=module -e '
import { pipeline } from "node:stream/promises";
import { NdjsonToMessageStream } from "@cucumber/message-streams";
import { CucumberHtmlStream } from "@cucumber/html-formatter";

await pipeline(process.stdin, new NdjsonToMessageStream(),
  new CucumberHtmlStream(), process.stdout);
' < "your-run.ndjson" > report.html
```

Conversion is local. Both files can contain screenshots with app data,
so review them before attaching either file to a public issue.

### Try an intentional failure

The example wires this hook in
[`example/lib/export/`](example/lib/export/): web downloads the file in
the browser; device builds write it to a temp file.

1. Open **Run automations** in the example and select
   [**Cucumber screenshots (fails on purpose)**](example/assets/dev_flows/cucumber_failure_demo.json)
   in the **Quality** domain. Run it in **Follow** pace.
2. The flow taps **Sign in** with an empty email and deliberately fails an
   assertion. Choose **View results** and open the failed step to compare
   the login screen before and after the validation message.
3. Choose **Cucumber** to export the NDJSON, then convert it to HTML to
   see the screenshots attached to the failed step.

The flow is marked **Manual** so the default, unfiltered **Run All** skips it.

## Parameter interpolation

| Expression | Result |
| --- | --- |
| `$today` | `YYYY-MM-DD` for today |
| `$today+2d` | ISO date two days ahead |
| `$today-1d.day` | Day-of-month number (no padding) |
| `$today.year` | Current year |
| `$vars.field` | Value extracted earlier in the flow |
| `$steps[0].field` | Extracted field from step index `0` |
| `$timestamp` | Run timestamp substituted in strings |

## Host hooks

Design-system widgets are not hardcoded. Register them at startup:

```dart
UiDriver.registerWidgetType(
  'PrimaryButton',
  (widget) => widget is PrimaryButton,
);
UiDriver.buttonTapResolver = (element) { /* onPressed, or null */ };
UiDriver.enabledTest = (element) => true;
UiDriver.loaderTest = (widget) => widget is CircularProgressIndicator;
UiDriver.dropdownButtonTest = (widget) => widget is MyDropdown;
UiTextResolver.lookup = (key) => myLocalizations.lookup(key);

FannyTheme.apply(
  primary: myBrandBlue,
  ink: myInk,
  dialogBuilder: (spec) => MyPrimaryDialog(
    titleText: spec.titleText,
    bodyText: spec.bodyText,
    body: spec.body,
    primaryButtonText: spec.primaryButtonText,
    secondaryButtonText: spec.secondaryButtonText,
    onTapPrimaryButton: spec.onTapPrimaryButton,
    onTapSecondaryButton: spec.onTapSecondaryButton,
    cancelableDialog: spec.cancelableDialog,
    maxWidth: spec.maxWidth,
  ),
);

UiFlowConfig.configure(
  leaveRunnerShell: (context) async { /* pop Fanny */ },
  reopenFannyFlow: (context) { /* push FlowRunnerPage */ },
);

// Host fetches the catalog. Fanny never sees the URL.
FannyAssets.extraCatalog = () async {
  final response = await myClient.get(Uri.parse(catalogUrl));
  if (response.statusCode != 200) {
    throw StateError('HTTP ${response.statusCode}');
  }
  return response.body; // {"flows":[...]}
};
```

`FannyAssets.extraCatalog` runs once when the runner opens. The host
owns the request. The returned JSON uses the same `flows` shape as
`assets/dev_flows/`. A matching `id` replaces the asset copy and shows
a **Host** badge. A failure keeps the asset flows and shows a notice.

`dialogBuilder` is used for text confirmations (`bodyText`). Dialogs with a
custom `body` widget (Run All summary) keep Material `AlertDialog` so rich
layout works. Without a builder, every Fanny dialog uses that Material style
tinted with `FannyTheme.primary`.

`FlowTraffic.capture` can record HTTP traffic for the step report; the default
capture does nothing.

## What it does not do

Fanny lives inside your Flutter app, which sets clear limits. None of these
are on a roadmap to change:

- **Anything outside the Flutter tree.** OS permission prompts, native
  share sheets, the system keyboard's own chrome, notifications — Fanny
  cannot see or tap them. `ui.hideKeyboard` dismisses the field, not the
  platform UI.
- **Platform views.** A WebView or a native map renders outside the widget
  tree; Fanny can tap *around* it, not inside it.
- **More than one app.** No app switching, no deep-link journeys that leave
  the build and come back.
- **Gated CI.** A flow starts from the HUD in a running build, so it is not
  a pipeline gate. You can archive a run (**JSON** report, **JUnit**, or
  a Cucumber Messages export), but keep `integration_test`,
  Patrol or Maestro for the gate itself.
- **Layout audits in release builds.** `ui.auditScreen` listens for the
  framework's overflow errors, and Flutter only reports those in debug.
- **Video.** Evidence is a small PNG per step plus the screen outline, not
  a recording.

## Example

The [`example/`](example/) app is **Field desk**, a small field-service
app with a responsive shell (navigation rail or bottom bar), a dashboard,
the Open/Done board, job detail, scheduling, an inbox and settings. It
ships its own design system, so it wires every host hook a real app
needs:

- `registerWidgetType` per button variant, `buttonTapResolver`,
  `enabledTest`, `loaderTest`, `iconResolver`,
  `FannyTheme.apply(dialogBuilder:)`
- `UiTextResolver.lookup` with English / Spanish, so flows find controls
  by `l10n` key instead of by the visible string
- `FannyAssets.extraCatalog` (Host badge) and `UiFlowConfig.resetToHome`

Around 20 flows cover the surface: `repeat` (`times` and `whileVisible`),
`retry` on a handler that fails twice, `continueOnFail`, `alwaysRun`
cleanup, `when.platform` / `when.visible` / `skipGroup`,
`ui.auditScreen`, `ui.swipe`, finders by `icon` / `label` / `below` /
`{"enabled": true}`, and `$today+2d` / `$timestamp` / `$steps[n]`.

Settings has an **automation lab** (broken layout, flaky sync, offline,
host catalog) so the failure paths are reproducible on demand. The
default, unfiltered **Run All** skips flows marked **Manual**, including
the [Cucumber screenshots demo](#try-an-intentional-failure). The app opens
in dark mode and in Follow pace, so the HUD is watchable from the first step.

Live: [lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/)

```bash
cd example && flutter run -d chrome
```

## Versioning and support

Fanny follows [semver](https://semver.org). From **1.0.0** the public API —
`FlowRunnerPage`, the `UiDriver` host hooks, `UiFlowConfig`, `FannyAssets`,
the `ui.*` action set and the flow JSON schema — is stable: new actions and
parameters arrive in minor releases, and anything that would break an
existing catalog waits for the next major. Every release is listed in the
[changelog](CHANGELOG.md).

It is not a side project we might drop: Fanny is the automation tool for
our own production Flutter apps on iOS, Android and Web, so it keeps
getting fixed as those apps move. Each release is tested against the
current stable Flutter (minimum `3.32.0`).

Found a bug, or a flow that cannot express what you need?
[Open an issue](https://github.com/lovemydocs/fanny/issues) — a failing
step's report (**Copy failure report** in the HUD) is usually all we need
to reproduce it. Pull requests are welcome; see
[CONTRIBUTING.md](CONTRIBUTING.md).

## Try it

The fastest way to judge Fanny is to watch it drive an app:

1. Open the [live demo](https://lovemydocs.github.io/fanny/) and run
   **Finish job** in Follow pace.
2. Add the dependency and follow the [Quick start](#quick-start) — a first
   flow in your own app takes about ten minutes.
3. Tell us how it went in an
   [issue](https://github.com/lovemydocs/fanny/issues). We read them.

## Learn more

- [API reference](https://pub.dev/documentation/fanny/latest/)
- [Flow JSON Schema](schema/fanny-flow.schema.json)
- [Example app](example/)
- [Changelog](CHANGELOG.md)
- [Issues](https://github.com/lovemydocs/fanny/issues)
- [Contributing](CONTRIBUTING.md)
