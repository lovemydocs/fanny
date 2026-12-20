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

`FannyAssets.extraCatalog` runs once when the catalog is loaded — when the
runner page opens, and when a tool asks through `ext.fanny.*`. The host owns
the request. The returned JSON uses the same `flows` shape as
`assets/dev_flows/`, goes through the same parse and lint, and a flow whose
`id` already exists under assets replaces it. Those flows carry a tag in the
list: `FannyAssets.extraCatalogLabel`, **Host** unless you rename it. A throw
or a bad catalog keeps the asset flows and shows the reason as a notice —
Fanny never starts with half a catalog.

## Flows from a URL

Flows do not have to ship inside the build. Point the hook at a file you host
and QA can fix a finder, or add a flow, without waiting for a release.

This repo hosts one, and the demo runs against it:

```sh
cd example
flutter run -d chrome --dart-define=FANNY_CATALOG_URL=\
  https://raw.githubusercontent.com/lovemydocs/fanny/main/example/remote_flows/field_desk_remote.json
```

[`field_desk_remote.json`](../example/remote_flows/field_desk_remote.json) is
an ordinary catalog — the same `{"flows": [...]}` a bundled file holds, with
the same `$schema` line, so an editor validates it where you write it. The
demo's side of it is six lines
([`host_catalog.dart`](../example/lib/data/host_catalog.dart)):

```dart
const catalogUrl = String.fromEnvironment('FANNY_CATALOG_URL');

Future<String?> loadHostCatalog() async {
  final response = await myClient.get(Uri.parse(catalogUrl));
  if (response.statusCode != 200) {
    throw StateError('HTTP ${response.statusCode} from $catalogUrl');
  }
  return response.body;
}
```

`remote_smoke` then shows up in the flow list with a **Remote** chip, because
the demo sets `FannyAssets.extraCatalogLabel = 'Remote'` when a URL is
configured, and opening it names the origin under the title. A bundled flow
names its file there instead — `assets/dev_flows/find_job.json` — so "can I
fix this one without shipping a build?" is answered where you are standing.

**The two sources are one catalog.** Remote flows and bundled flows sit in the
same list, run in the same **Run All**, and gate the same build; a remote flow
can `ui.runFlow` a bundled fragment and the other way round. Origin is a label
on a flow, not a mode the runner is in. The one rule is the id: a remote flow
whose `id` already exists in assets replaces it, which is how you fix a
bundled flow from a server without shipping anything.

Lint it with the bundled ones, in one run — they end up as one catalog, and a
served flow may call a bundled fragment:

```sh
dart run fanny:fanny_lint assets/dev_flows --served remote_flows
```

`--served` keeps those catalogs out of the `flutter: assets:` check, which they
will never satisfy, and in everything else. This repo's CI runs exactly that
line, so the hosted copy cannot drift from the app that fetches it.

Worth knowing before you point it at production:

- **Fanny makes no request.** No HTTP client, no URL, no credentials, no
  retry policy — the host's client does all of it, so the catalog can sit
  behind the same auth as everything else your app fetches.
- **It is fetched once per load**, not watched. Reopening the runner page
  fetches again; a flow already on screen does not change under you.
- **A hosted catalog is code you are running.** Anyone who can edit that file
  can drive your app wherever the flows can reach, so host it where you would
  host the app's own config — a private bucket, a signed URL, a repo with
  review — not a public gist. The lint runs on what comes back, which stops a
  typo, not a decision.
- **On web, CORS applies.** `raw.githubusercontent.com` answers
  `access-control-allow-origin: *`, so it works from a browser build; your
  own host may not.
- **Offline is not an error path you can skip.** A throw keeps whatever
  `assets/dev_flows/` holds, which is the reason to keep a smoke flow
  bundled even when the catalog lives on a server.

## Say what your own actions take

An `app.*` handler takes whatever you want, and nothing used to know that:
the linter could only say "unknown action", `ext.fanny.ping` listed a bare
name, and a model writing a flow had to guess. Tell it once, at
registration:

```dart
FlowHandlerRegistry.instance.register(
  'app.http',
  exampleHttp,
  spec: const FannyActionSpec(
    description: 'One HTTP request through the host client',
    requiredParams: {'method', 'path'},
    optionalParams: {'body'},
    returns: {'status', 'json'},
  ),
);
```

With it, a step that leaves out `path` is reported as `missing-param` —
the same rule a `ui.*` step gets, in the HUD's **Paste**, through
`ext.fanny.*` and in your gate — and `ext.fanny.ping` answers with
`actionSpecs`, so a tool knows what to pass without reading your source.
It is entirely optional: a `register` without a spec behaves exactly as it
always has.

The spec is data, not a handler, which is what lets the Flutter-free linter
read it. `dart run fanny:fanny_lint` runs outside the app and has no
registry, so there it stays `--app-actions a,b`.

## Fanny's own look is not a hook

There is nothing here for colors. Fanny is a tool a tester opens over your
app, and it looks the same in every app it is opened in: one light chrome,
fixed. `FannyTheme.apply`, the dark `terminal` preset and the `dialogBuilder`
hook are gone as of 1.6.0 — a panel that looked different in every app was
harder to recognise in a screenshot, harder to document and harder to answer
a question about than one that always looks like itself.

What the host still owns is everything that decides whether a *flow* works:
the hooks above, the handlers, the localisation, the navigation and the
catalog. Your dialog still matters to Fanny as a **target** —
`UiDriver.registerWidgetType` plus `UiDriver.dialogTypeNames` is how
`ui.confirmDialog` names it — it just no longer renders Fanny's own prompts.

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

