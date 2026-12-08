# Fanny

Fanny runs JSON flows inside a Flutter app. A small HUD drives the live
widget tree: tap, type, wait, scroll, and repeat steps without a separate
driver process.

## Install

```yaml
dependencies:
  fanny: ^0.1.0
```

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

## Date params

Step params can use relative dates:

| Expression | Result |
| --- | --- |
| `$today` | `YYYY-MM-DD` for today |
| `$today+2d` | ISO date two days ahead |
| `$today-1d.day` | Day-of-month number (no padding) |
| `$today.year` | Current year |

Use `$today+2d.day` as `text` when tapping a calendar day cell.

## Host hooks

Design-system widgets are not hardcoded. Register them at startup:

```dart
UiDriver.registerWidgetType('PrimaryButton', (widget) => widget is PrimaryButton);
UiDriver.buttonTapResolver = (element) { /* return onPressed, or null */ };
UiDriver.enabledTest = (element) => true;
UiDriver.loaderTest = (widget) => widget is CircularProgressIndicator;
UiTextResolver.lookup = (key) => myLocalizations.lookup(key);
```

`FlowTraffic.capture` can record HTTP traffic for the step report. The
default capture does nothing.

## Example

See `example/` for a two-step flow on a Material button.
