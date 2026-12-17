<!-- Linked from README.md. Teaching Fanny a design system it has never seen. -->

# Host hooks

Design-system widgets are not hardcoded. Register them at startup — or let
the [`fanny-host-hooks`](../skills/fanny-host-hooks) skill work out which of
these a symptom calls for:

```dart
UiDriver.registerWidgetType(
  'PrimaryButton',
  (widget) => widget is PrimaryButton,
);
UiDriver.buttonTapResolver = (element) { /* onPressed, or null */ };
UiDriver.enabledTest = (element) => true;
UiDriver.loaderTest = (widget) => widget is CircularProgressIndicator;
UiDriver.dropdownButtonTest = (widget) => widget is MyDropdown;

// Controls Fanny cannot know by type: your own, and Material or Cupertino
// from the standalone packages, whose classes differ from the SDK's.
UiDriver.controlTest = (widget) => widget is PrimaryButton;
UiDriver.dialogRouteTest = (route) => route is MyModalRoute;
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

