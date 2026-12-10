<p align="center">
  <a href="https://github.com/lovemydocs/fanny">
    <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny-banner.png?v=0.5.38" alt="Fanny" />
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
  — Open flows → run <strong>Build setlist</strong> (Follow pace):
  drag, scroll, <code>$vars</code>, dialog.
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny_demo.gif?v=0.5.38" alt="Fanny demo" />
</p>

## Why Fanny

Most UI tools run **outside** your app. Fanny runs **inside** it.

| | Fanny | `integration_test` / Patrol | Maestro |
| --- | --- | --- | --- |
| Where it runs | Same isolate, live tree | Test isolate / driver | External automation |
| Authoring | JSON flows + optional Dart handlers | Dart tests | YAML flows |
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
  fanny: ^0.5.38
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
      "id": "build_setlist",
      "name": "Build setlist",
      "layer": "ui",
      "steps": [
        {
          "id": "suggest",
          "action": "app.suggest",
          "extract": { "title": "title" }
        },
        {
          "id": "drag_vinyl",
          "action": "ui.drag",
          "params": {
            "fromKey": "ideaVinyl",
            "toKey": "laneSetlist",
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
          "id": "tap_publish",
          "action": "ui.tap",
          "params": { "key": "publishButton" }
        },
        {
          "id": "confirm_live",
          "action": "ui.confirmDialog",
          "params": {
            "dialogType": "AlertDialog",
            "primaryType": "FilledButton",
            "button": "primary"
          }
        },
        {
          "id": "wait_live",
          "action": "ui.waitFor",
          "params": { "key": "liveLabel", "visible": true }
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

Open **Open flows** → run **Build setlist**. The demo starts in Follow
pace so you can watch the HUD drag a track, scroll, type `$vars.title`,
confirm, and wait for **Live: …**.

## Record a flow

Open the flow list and tap **Record**. Fanny leaves the runner and a
small chip stays on top of the app. Drag the chip if it covers a
control. Use the app as you normally would. **Record** is only shown
while the runner is idle.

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
| `ui.enterText` | Type into a text field |
| `ui.readText` | Read visible text under a match |
| `ui.selectOption` | Open a dropdown by `key`, then tap the item `text` |
| `ui.confirmDialog` | Wait for `dialogType`, tap primary or secondary |
| `ui.scrollUntilVisible` | Scroll until a match is visible |
| `ui.drag` / `ui.swipe` | Pointer gestures; `ui.drag` accepts optional `placement`: `before`, `center`, or `after` |
| `ui.longPress` / `ui.doubleTap` | Extra gestures |
| `ui.auditScreen` | Report layout overflows / FlutterErrors on the current screen |
| `ui.hideKeyboard` | Unfocus the keyboard |
| `ui.back` | Pop the current route |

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
  "id": "wait_live",
  "name": "Wait for Live",
  "action": "ui.waitFor",
  "params": { "key": "liveLabel", "visible": true },
  "expect": [
    { "path": "status", "equals": "ok" }
  ]
}
```

## Evidence

Each UI step stores a small PNG of the live frame. The HUD filmstrip
shows those frames as the run progresses. **Copy run report** pastes a
JSON summary of the run (no PNG payloads). **Copy JUnit** pastes the
same run as JUnit XML for a QA archive.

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
```

`dialogBuilder` is used for text confirmations (`bodyText`). Dialogs with a
custom `body` widget (Run All summary) keep Material `AlertDialog` so rich
layout works. Without a builder, every Fanny dialog uses that Material style
tinted with `FannyTheme.primary`.

`FlowTraffic.capture` can record HTTP traffic for the step report; the default
capture does nothing.

## Example

The [`example/`](example/) app shows:

- A dark **setlist** board with lane scroll only (footer stays on screen)
- Nested `ui.runFlow`, `when`, room `selectOption`, Door long-press / back
- Follow pace by default so the HUD is watchable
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
