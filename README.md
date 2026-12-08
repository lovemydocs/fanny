# Fanny

In-app JSON flow runner for Flutter. A small HUD drives the **live** widget
tree — taps, text, dialogs, waits — without a separate driver process.

**[Live demo](https://lovemydocs.github.io/fanny/)** — Open flows → run
**Save profile** to watch the HUD drive the page.

![Fanny demo](doc/fanny_demo.gif)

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
  fanny: ^0.5.3
```

No `flutter_bloc` or code generation required.

## Quick start

1. Register UI handlers (and any app actions).
2. Ship JSON under `assets/dev_flows/`.
3. Open `FlowRunnerPage` from a debug menu.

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
      "id": "demo_save_profile",
      "name": "Save profile",
      "layer": "ui",
      "steps": [
        {
          "id": "enter_name",
          "name": "Enter display name",
          "action": "ui.enterText",
          "params": { "key": "nameField", "text": "Ada Lovelace" }
        },
        {
          "id": "tap_save",
          "name": "Tap Save",
          "action": "ui.tap",
          "params": { "key": "saveButton" }
        },
        {
          "id": "confirm_save",
          "name": "Confirm dialog",
          "action": "ui.confirmDialog",
          "params": {
            "dialogType": "AlertDialog",
            "primaryType": "FilledButton",
            "button": "primary"
          }
        },
        {
          "id": "wait_saved",
          "name": "Wait for Saved label",
          "action": "ui.waitFor",
          "params": { "key": "savedLabel", "visible": true }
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

Open **Open flows** → run **Save profile**. Fanny leaves the runner, shows
the HUD on the home screen, types the name, confirms the dialog, and waits
for `Saved: …`.

## UI actions

`registerFannyUiHandlers` installs these `ui.*` actions:

| Action | Role |
| --- | --- |
| `ui.tap` | Tap a matched widget |
| `ui.waitFor` | Wait until a widget exists (optionally visible / enabled) |
| `ui.waitUntilGone` | Wait until a match disappears |
| `ui.enterText` | Type into a text field |
| `ui.readText` | Read visible text under a match |
| `ui.selectOption` | Open a dropdown by `key`, then tap the item `text` |
| `ui.confirmDialog` | Wait for `dialogType`, tap primary or secondary |
| `ui.scrollUntilVisible` | Scroll until a match is visible |
| `ui.drag` / `ui.swipe` | Pointer gestures |
| `ui.longPress` / `ui.doubleTap` | Extra gestures |
| `ui.hideKeyboard` | Unfocus the keyboard |
| `ui.back` | Pop the current route |

## Find widgets

| Param | Meaning |
| --- | --- |
| `text` | Visible text |
| `key` | `ValueKey` string |
| `type` | Widget type registered with `UiDriver.registerWidgetType` |
| `icon` | Name resolved by `UiDriver.iconResolver` |
| `below` / `above` | Nested finder |
| `enabled` | Wait until `UiDriver.enabledTest` returns true |
| `timeoutSeconds` | Give up after this many seconds |

`confirmDialog` needs `dialogType` and `primaryType` (and `secondaryType`
when `button` is `secondary`).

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

- A small profile form (`enterText` → `tap` → `confirmDialog` → `waitFor`)
- An `app.stamp` flow with `$vars` extract (non-UI layer)
- Host wiring for `AlertDialog` / `FilledButton` and `UiFlowConfig`

Live: [lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/)

```bash
cd example && flutter run -d chrome
```
