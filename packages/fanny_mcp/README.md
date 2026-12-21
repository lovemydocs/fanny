# fanny_mcp

An MCP stdio server for connecting coding agents to Fanny through the Dart VM
Service. It is a standalone Dart package: it does not add a dependency to
Fanny's Flutter package or register service extensions in your app.

## 1. Register Fanny in the host app

The host app explicitly opts in, in the same isolate as its widget tree:

```dart
registerFannyUiHandlers(FlowHandlerRegistry.instance);
registerFannyServiceExtensions();
```

See [Fanny's service extension guide](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) for the
full host setup. The VM Service must be available; compiled web builds served
as static files are not supported. Web apps work under DDC with `flutter run`.

## 2. Capture the current VM Service URI

Run the app from its project directory:

```sh
flutter run --vmservice-out-file=.fanny-vm-uri -d chrome
```

The same option works for native/desktop runs. The URI file is reread whenever
the app's VM Service connection changes, so the MCP server does not need to be
reconfigured or restarted after relaunching the app.

Add the generated file to the **host application's** `.gitignore`:

```gitignore
.fanny-vm-uri
```

It contains the local VM Service authentication token; never commit or share
it.

## 3. Install and configure an agent

After publication, install the executable once:

```sh
dart pub global activate fanny_mcp
```

For a local checkout before publication, use
`dart pub global activate --source path /path/to/fanny/packages/fanny_mcp`.

Start with this read-only Cursor configuration in `.cursor/mcp.json`:

```json
{
  "mcpServers": {
    "fanny": {
      "command": "fanny_mcp",
      "args": ["--vm-service-uri-file", ".fanny-vm-uri"]
    }
  }
}
```

For intentional interaction, add the opt-in flag:

```json
{
  "mcpServers": {
    "fanny": {
      "command": "fanny_mcp",
      "args": ["--vm-service-uri-file", ".fanny-vm-uri", "--allow-mutations"]
    }
  }
}
```

Use the same command and arguments in an MCP stdio configuration for Claude
Code or Copilot in VS Code. Start the bridge with the app project as its
working directory, or pass an absolute URI-file path.

`--vm-service-uri` and `FANNY_VM_SERVICE_URI` are alternatives for a fixed URI.
Do not configure more than one URI source. The bridge accepts only loopback
destinations: `127.0.0.0/8`, `::1`, or `localhost` when every resolved address
is loopback. It rejects LAN addresses (including the host machine's own
addresses), `0.0.0.0`, and other hosts. For a remote app, use a private tunnel
that terminates on local loopback; the bridge does not expose a network
listener. URI paths are preserved for Dart VM authentication and never logged
or included in `fanny_ping`.

## Tools

| Tool | Purpose |
| --- | --- |
| `fanny_ping` | Fanny protocol/capabilities and bridge mode/source |
| `fanny_outline` | Live widget outline |
| `fanny_catalog` | Available flows |
| `fanny_step` | One action with an optional stabilized outline |
| `fanny_run` | Start one flow |
| `fanny_run_all` | Start the selected/default batch |
| `fanny_report` | Read a flow report (`format=batch` for Run All) |
| `fanny_close` | Close the HUD after reading a failed run |
| `fanny_shot` | Return the live frame as MCP image content |
| `fanny_recording` | Read recording state/latest catalog; start/stop when enabled |

Without `--allow-mutations`, `fanny_step`, `fanny_run`, `fanny_run_all`, and
`fanny_close` are not advertised or dispatched. Recording exposes only
`status` and `latest`. `fanny_ping` reports `bridge.mutationsAllowed: false`
and tells the agent which flag enables interaction. Fanny still requires
`confirm=true` for a flow marked as mutating; the bridge never supplies
confirmation on the caller's behalf.

`fanny_run` and `fanny_run_all` acknowledge launch, not completion. Poll
`fanny_report` for the final status, using `format=batch` for a batch. A failed
single run can leave the HUD up; read its report, then call `fanny_close`.

## Compact responses

`fanny_outline` and `fanny_step` default to `format: "compact"`. Compact rows
use the versioned `fanny-outline/1` format, one physical line per widget, and
preserve the displayed `type`, `text`, `label`, `key`, order, and duplicates.
The bridge does not invent roles, coordinates, or actionable element IDs.
Unrecognized rows are escaped instead of interpreted. Truncation is explicit.
Use `format: "raw"` to get Fanny's original response.

After a successful compact `fanny_step` that can change the screen, the bridge
waits 150 ms, then samples every 200 ms until two consecutive outlines match
or the 1.8 s budget expires. Read, assert, and wait actions skip sampling by
default; pass `snapshot: true` to sample anyway.
These defaults can be adjusted with `--outline-initial-delay-ms`,
`--outline-sample-interval-ms`, and `--outline-budget-ms`. A result marked
`timedOut` means the observed outlines did not converge; it does not mean the
app's animations, network, or background work have finished. Pass
`snapshot: false` for steps that only read or for screens with continuously
changing text such as clocks and counters. A failing step keeps Fanny's exact
finder error; its accompanying outline is compacted without another UI action.
Raw responses never trigger an additional snapshot.

The VM Service URI is read again for each tool call. If its file changes, the
bridge reconnects and revalidates the isolate and Fanny protocol. If a
connection is lost while an action is in flight, the result is reported as
unknown and the action is **never retried**; reconcile the app state before
issuing another action.

The outline, screenshots, reports, and recorded catalogs can contain visible
application data. Use a test build and test accounts when connecting an agent.

## Development

```sh
cd packages/fanny_mcp
dart pub get
dart analyze
dart test
dart pub publish --dry-run
```

The companion package publishes independently from `fanny`; its release does
not trigger a core release.
