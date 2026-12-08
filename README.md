# Fanny

Fanny runs JSON flows inside a Flutter app. A small HUD drives the live
widget tree: tap, type, wait, scroll, and repeat steps without a separate
driver process.

## Install

```yaml
dependencies:
  fanny: ^0.5.0
```

Fanny depends only on the Flutter SDK (no `flutter_bloc`).

## Run a flow

Register your own actions, then open the runner:

```dart
import 'package:fanny/fanny.dart';

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowHandlerRegistry.instance.register('app.greet', (params) async {
    return {'status': 'ok', 'name': params['name']};
  });
  runApp(const MyApp());
}
```

Open `FlowRunnerPage` from a debug menu. Fanny loads every `*.json` file
under `assets/dev_flows/`. Add more folders with `FannyAssets.prefixes`.

```json
{
  "flows": [
    {
      "id": "hello",
      "name": "Hello",
      "layer": "ui",
      "steps": [
        {
          "id": "tap_hello",
          "name": "Tap Hello",
          "action": "ui.tap",
          "params": {"text": "Hello"}
        }
      ]
    }
  ]
}
```

Declare the folder in your app `pubspec.yaml`:

```yaml
flutter:
  assets:
    - assets/dev_flows/
```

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

`ui.tap`, `ui.enterText`, `ui.waitFor`, and the other `ui.*` actions accept:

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

Use `$today+2d.day` as `text` when tapping a calendar day cell.

## Host hooks

Design-system widgets are not hardcoded. Register them at startup:

```dart
UiDriver.registerWidgetType('PrimaryButton', (widget) => widget is PrimaryButton);
UiDriver.buttonTapResolver = (element) { /* return onPressed, or null */ };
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
```

Without `dialogBuilder`, Fanny uses a Material `AlertDialog` tinted with
`FannyTheme.primary`. `FlowTraffic.capture` can record HTTP traffic for the
step report; the default capture does nothing.

## Example

See `example/` for a two-step flow on a Material button.
