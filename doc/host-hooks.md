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

## The calls a step made

`FlowTraffic.capture` records outbound HTTP while a step runs. The default
does nothing: Fanny has no HTTP client of its own and never wraps yours
behind your back. You install an interceptor, and every step then carries the
calls it made.

The interface is two methods — `start()` before a step, `stop()` returning
the commands after it — so any client can feed it. With `package:http` it is
a `BaseClient` that forwards and records
([the example's, in full](../example/lib/data/recording_client.dart)):

```dart
class RecordingClient extends http.BaseClient {
  RecordingClient({required this.capture, http.Client? inner})
    : _inner = inner ?? http.Client();

  final ExampleCurlCapture capture;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (capture.isActive) capture.record(_toCurl(request));
    return _inner.send(request);
  }
}

void main() {
  FlowTraffic.capture = exampleCurlCapture;   // beside your other hooks
  runApp(const MyApp());
}
```

Then route your app's requests through that client. Anything it does not see
— a Dio instance, a native SDK, a websocket — contributes nothing, which is
the usual reason a step comes back with no calls.

What you get: each step in the HUD shows its commands with a copy button, the
execution panel copies the whole run's, and a
[Cucumber report](reports.md) attaches them as text next to the failure
screenshots. The shape is whatever your interceptor writes — the example
writes `curl -X POST 'url' -H 'header' --data 'body'`, which pastes straight
into a terminal.

Two things to decide while you write it. A recorded command carries whatever
headers the request carried, **authorization tokens included**, so treat a
report like a credential before you attach it to a public issue — and
consider redacting them in the interceptor, which is the only place that can.
And keep the recording cheap: it runs on every step of every flow.

