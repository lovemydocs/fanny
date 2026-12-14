<p align="center">
  <a href="https://github.com/lovemydocs/fanny">
    <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny-banner.png?v=0.5.43" alt="Fanny" />
  </a>
</p>

<p align="center">
  In-app JSON flow runner for Flutter. A small HUD drives the
  <strong>live</strong> widget tree — taps, text, dialogs, waits —
  without a separate driver process.
</p>

<p align="center">
  <a href="https://pub.dev/packages/fanny">
    <img src="https://img.shields.io/pub/v/fanny.svg" alt="pub package" />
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
  — Open <strong>Flows</strong> → run <strong>Finish job</strong> (Follow pace):
  sign-in, drag, scroll, <code>$vars</code>, dialog.
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny_demo.gif?v=0.5.43" alt="Fanny demo" />
</p>

## Why Fanny

Most Flutter UI testing tools take a lot of effort to set up and even more to maintain. Without a dedicated UI automation team, keeping external suites in sync with a fast-moving app becomes a bottleneck.

Developers and QA run the flows as part of their work. A release manager or a product owner can start the same flow inside the app when they want to see a release for themselves, with no external driver and no heavy test harness. Watching it run live is enough to check what is about to ship.

The package stays small and clean. Its only dependency is the Flutter SDK, and there is no code generation to maintain.

We use it on our production Flutter apps for iOS, Android, and Web, across 30 countries and several languages.

The package is named after Fanny, our team's QA engineer.

Most UI tools run **outside** your app. Fanny runs **inside** it.

| | Fanny | `integration_test` / Patrol | Maestro |
| --- | --- | --- | --- |
| Where it runs | Same isolate, live tree | Test isolate / driver | External automation |
| Authoring | JSON catalog, written by you or a model | Dart tests | YAML flows |
| Design-system widgets | Host hooks (`registerWidgetType`, dialog builder, …) | Finders in test code | Accessibility / view IDs |
| UI + app/API steps | Same runner (`ui.*` and `app.*`) | Separate layers | UI-focused |
| Dependencies | Flutter SDK only | Test packages + often extra tooling | CLI / cloud runner |
| Best for | Dev/QA iteration, repro, smoke inside a debug menu | Formal CI regression | Black-box E2E / multi-app |

Fanny does **not** replace CI E2E. Use it to author and debug flows quickly;
keep Patrol / `integration_test` / Maestro for gated pipelines when you need
them.

## Install

```yaml
dependencies:
  fanny: ^0.5.43
```

No `flutter_bloc` or code generation required.

## Quick start

1. Register UI handlers (and any app actions).
2. Ship JSON under `assets/dev_flows/`.
3. Open `FlowRunnerPage` from a debug menu.

Point the editor at the catalog schema for autocomplete:

```json
{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": []
}
```

```dart
import 'package:fanny/fanny.dart';

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowHandlerRegistry.instance.register('app.stamp', (params) async {
    return {'stamp': params['label'] ?? 'ok'};
  });
  runApp(const MyApp());
}
```

```yaml
flutter:
  assets:
    - assets/dev_flows/
```

Example UI flow (see `example/`):

```json
{
  "flows": [
    {
      "id": "finish_job",
      "name": "Finish job",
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

Try it in the browser: **[lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/)**.

Or run locally:

```bash
cd example && flutter run -d chrome
```

Open **Flows** → run **Finish job**. The full catalog flow resets,
signs in (`sign_in`), then uses the hidden `add_job` fragment. Follow
pace shows the HUD sign in, drag a job, scroll, type `$vars.title`,
confirm, and wait for **Done: …**.

## Write a flow with a model

Fanny already runs JSON. Any chat works: no plugin, no CLI, no special
mode. You describe the journey with the labels and `ValueKey`s in front
of you. The model turns that into steps the HUD already knows how to
run. A recording only knows what you touched. The same reply can use a
key from the code, call an `app.*` handler, reuse a fragment with
`ui.runFlow`, and add an `expect`. Paste the prompt, fill the blanks,
save the JSON under `assets/dev_flows/`, and run it from the list. Or
copy the JSON block and tap **Paste** on the list — it lasts only for
this session. With the app on the screen you care about, open Fanny and
tap **Screen** to copy keys, texts, and labels for the Labels and
ValueKeys blank. If a step fails, the HUD says which finder missed;
fix that step and run again.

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
emailField, passwordField, signInButton, laneOpen, laneDone, jobBoiler,
jobGutters, siteField, noteField, doneButton, doneLabel. Site option
text: Oak St. Dialog: AlertDialog, primary FilledButton, secondary
TextButton.

Registered types:
none

App handlers (id and what they return):
app.resetBoard signs out and clears Done. app.suggest returns
{ "title": "Boiler follow-up" }. Use that title as $vars.title.

Fragments to call with ui.runFlow:
sign_in, hidden. Enters ada@field.test / field-note and waits for
laneOpen. add_job, hidden. The parent passes fromKey. The fragment
scrolls that key inside laneOpen (ui.scrollUntilVisible), then ui.drag
from that key to laneDone. The parent calls it twice, with fromKey
jobBoiler and jobGutters. The Gutters call has when.visible on
jobGutters.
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
**Copy run report** pastes a JSON summary of the run (no PNG payloads).
**Copy JUnit** pastes the same run as JUnit XML for a QA archive.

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

## Example

The [`example/`](example/) app shows:

- **Field desk**: light login + Open/Done job board (lane scroll only)
  and a search field that filters Open
- Login error cases, nested `ui.runFlow`, `when`, site `selectOption`,
  Site long-press / back
- **Find job**: assert Boiler above Gutters, type into `searchField`,
  wait for Boiler, assert Pump is gone; hide keyboard only on mobile
- Follow pace by default so the HUD is watchable
- **Ask for note** (`excludeFromRunAll`): `ui.ask` → type `$vars.note` →
  `ui.confirm` — run it by hand from the list
- **Network** flows: DummyJSON catalog and JSONPlaceholder GET/POST with
  cURL on each step

Live: [lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/)

```bash
cd example && flutter run -d chrome
```

## Learn more

- [API reference](https://pub.dev/documentation/fanny/latest/)
- [Flow JSON Schema](schema/fanny-flow.schema.json)
- [Example app](example/)
- [Changelog](CHANGELOG.md)
- [Issues](https://github.com/lovemydocs/fanny/issues)
