<p align="center">
  <a href="https://github.com/lovemydocs/fanny">
    <img src="https://raw.githubusercontent.com/lovemydocs/fanny/main/doc/fanny-mark.png" alt="Fanny" width="120" />
  </a>
</p>

<h1 align="center">fanny_mcp</h1>

<p align="center">
  <strong>Give your AI agent hands on your live Flutter app.</strong>
</p>

<p align="center">
  The <a href="https://modelcontextprotocol.io">MCP</a> companion of
  <a href="https://pub.dev/packages/fanny"><strong>Fanny</strong></a>. Copilot,
  Cursor, Claude Code or any MCP client can read the screen, tap, type, run
  your JSON flows and read their reports — on the app you already have running,
  in about a minute of setup.
</p>

<p align="center">
  <a href="https://pub.dev/packages/fanny">
    <img src="https://img.shields.io/pub/v/fanny.svg?label=fanny" alt="fanny on pub.dev" />
  </a>
  <a href="https://modelcontextprotocol.io">
    <img src="https://img.shields.io/badge/MCP-stdio-6E56CF" alt="MCP stdio" />
  </a>
  <a href="https://dart.dev">
    <img src="https://img.shields.io/badge/Dart-%3E%3D3.8.0-0175C2?logo=dart" alt="Dart SDK" />
  </a>
  <a href="https://github.com/lovemydocs/fanny/actions/workflows/ci.yml">
    <img src="https://github.com/lovemydocs/fanny/actions/workflows/ci.yml/badge.svg" alt="CI" />
  </a>
  <a href="https://opensource.org/licenses/MIT">
    <img src="https://img.shields.io/badge/license-MIT-green.svg" alt="license" />
  </a>
</p>

> **Fanny** runs UI flows written in JSON inside your app, with no driver
> process. **fanny_mcp** gives coding agents the same powers through the
> Model Context Protocol. It is a separate Dart executable: your app keeps
> Fanny's zero-dependency footprint, and nothing from this package ships in
> your build.

## Contents

- [At a glance](#at-a-glance)
- [How it fits with Fanny](#how-it-fits-with-fanny)
- [Quick start on Field Desk](#quick-start-on-field-desk)
- [Connect your agent](#connect-your-agent)
- [Cookbook: Field Desk use cases](#cookbook-field-desk-use-cases)
- [Tools](#tools)
- [Safety](#safety)
- [Compact output and stable snapshots](#compact-output-and-stable-snapshots)
- [Troubleshooting](#troubleshooting)
- [Development](#development)

## At a glance

| | |
| --- | --- |
| **What it is** | An MCP stdio server that wraps Fanny's [`ext.fanny.*` service extensions](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) as 10 tools |
| **What your app needs** | Fanny, plus one call: `registerFannyServiceExtensions()` |
| **What the agent gets** | A compact live outline, one-step actions with a stable snapshot afterwards, flow runs, reports, screenshots and recordings |
| **Default mode** | Read-only. Interaction is an explicit `--allow-mutations` |
| **Network** | Loopback only. No listener and no cloud |
| **Survives app restarts** | Yes. It rereads `--vmservice-out-file` on every call |
| **Token-friendly** | One line per widget (`fanny-outline/1`) instead of raw JSON |

What it is **not**: a test runner (use [Fanny's CI gate](https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md)),
a remote-control service, or a replacement for the JSON flows. It is the
fastest way to *write* and *fix* those flows.

## How it fits with Fanny

```mermaid
flowchart LR
  A["AI agent<br/>Copilot · Cursor · Claude Code"] -- "MCP (stdio)" --> B["fanny_mcp"]
  B -- "VM Service<br/>loopback + token" --> C["ext.fanny.*"]
  subgraph App["Your Flutter app (debug/profile run)"]
    C --> D["Fanny engine<br/>driver · flows · reports"]
    D --> E["Live widget tree"]
  end
  F[".fanny-vm-uri"] -. "reread on every call" .-> B
```

Every tool call goes through Fanny's own engine, so it follows the rules your
flows follow. Finders, `app.*` handlers, auto-wait, failure reports and the
deterministic `selectorRepair` suggestion all behave the same for an agent
and for your QA team.

## Quick start on Field Desk

[Field Desk](https://github.com/lovemydocs/fanny/tree/main/example) is the demo
app in the Fanny repository, and it already has every hook wired. Try the bridge
on it first, then copy the two lines into your own app.

**1. Run the app and write its VM Service URI to a file**

```sh
cd example
flutter run -d chrome --vmservice-out-file=.fanny-vm-uri
```

> [!IMPORTANT]
> Add `.fanny-vm-uri` to your `.gitignore`. It contains the local VM Service
> authentication token, so never commit or share it.

**2. Register the MCP server**

For Copilot in VS Code, create `.vscode/mcp.json` at the repository root:

```json
{
  "servers": {
    "fanny": {
      "type": "stdio",
      "command": "dart",
      "args": [
        "run", "bin/fanny_mcp.dart",
        "--vm-service-uri-file", "${workspaceFolder}/example/.fanny-vm-uri",
        "--allow-mutations"
      ],
      "cwd": "${workspaceFolder}/packages/fanny_mcp"
    }
  }
}
```

Run `dart pub get` once in `packages/fanny_mcp`, then start the server from the
MCP view, or with **MCP: List Servers → fanny → Start**.

**3. Ask**

> Use `fanny_ping` and tell me which actions and flows the app has.

That's it. Continue with the [cookbook](#cookbook-field-desk-use-cases).

**In your own app**, opt in next to your other Fanny wiring, in the same
isolate as the widget tree:

```dart
registerFannyUiHandlers(FlowHandlerRegistry.instance);
registerFannyServiceExtensions();
```

See the [service extension guide](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md)
for the full host setup.

## Connect your agent

Install the executable once:

```sh
dart pub global activate fanny_mcp
# or, from a checkout before publication:
dart pub global activate --source path /path/to/fanny/packages/fanny_mcp
```

Every client uses the same command and arguments. Begin with **read-only** and
add `--allow-mutations` once you want the agent to act on the app. Relative
URI-file paths resolve against the server's working directory, so prefer an
absolute path.

<details open>
<summary><strong>Copilot in VS Code</strong> · <code>.vscode/mcp.json</code></summary>

```json
{
  "servers": {
    "fanny": {
      "type": "stdio",
      "command": "fanny_mcp",
      "args": ["--vm-service-uri-file", "${workspaceFolder}/.fanny-vm-uri"]
    }
  }
}
```

</details>

<details>
<summary><strong>Cursor</strong> · <code>.cursor/mcp.json</code></summary>

```json
{
  "mcpServers": {
    "fanny": {
      "command": "fanny_mcp",
      "args": ["--vm-service-uri-file", "/abs/path/to/app/.fanny-vm-uri"]
    }
  }
}
```

</details>

<details>
<summary><strong>Claude Code</strong> · CLI</summary>

```sh
claude mcp add fanny -- fanny_mcp --vm-service-uri-file "$PWD/.fanny-vm-uri"
```

</details>

<details>
<summary><strong>Windsurf and other MCP clients</strong></summary>

Any client that launches an MCP **stdio** server works:

```json
{
  "mcpServers": {
    "fanny": {
      "command": "fanny_mcp",
      "args": ["--vm-service-uri-file", "/abs/path/to/app/.fanny-vm-uri"]
    }
  }
}
```

</details>

**Interactive mode** adds one argument to any of the above:

```json
"args": ["--vm-service-uri-file", "/abs/path/to/app/.fanny-vm-uri", "--allow-mutations"]
```

| Option | Meaning |
| --- | --- |
| `--vm-service-uri-file <path>` | Recommended. The file written by `flutter run --vmservice-out-file`. It is reread on every call |
| `--vm-service-uri <uri>` / `FANNY_VM_SERVICE_URI` | A fixed URI instead. Configure only one source |
| `--allow-mutations` | Advertise `fanny_step`, `fanny_run`, `fanny_run_all`, `fanny_close` and recording start/stop |
| `--outline-initial-delay-ms`, `--outline-sample-interval-ms`, `--outline-budget-ms` | Tune [snapshot stabilization](#compact-output-and-stable-snapshots) |

## Cookbook: Field Desk use cases

Each recipe gives a prompt you can paste, the tools the agent reaches for, and
what comes back. The excerpts come from real runs against Field Desk. Demo
account: `ada@field.test` / `field-note`.

### 1. Explore the app

> What can I automate in this app? Show me the current screen.

**Tools:** `fanny_ping` → `fanny_catalog` → `fanny_outline`

`fanny_ping` lists the registered actions (the `ui.*` built-ins plus Field
Desk's own `app.*` handlers, such as `app.resetBoard`). It also reports how
the bridge is configured:

```json
"bridge": { "mutationsAllowed": true, "version": "0.1.0", "uriSource": "file" }
```

`fanny_outline` returns one line per widget, ready for the agent to pick a
finder:

```text
fanny-outline/1 status=observed count=15 truncated=false
…
type=AppButton text="Sign in" key=signInButton
…
```

### 2. Drive the app by prompt

> Sign in with `ada@field.test` / `field-note` and tell me what the dashboard shows.

**Tools:** `fanny_step` × 3 (`ui.enterText`, `ui.enterText`, `ui.tap`)

```json
{ "action": "ui.tap", "params": { "key": "signInButton" } }
```

Each step returns its result and then a **stable snapshot** of the next screen,
so the agent doesn't need a separate outline call or a `sleep`. On Field Desk
it then reports *"Signed in as ada@field.test"*, the Open 8 / Done 0 /
Overdue 2 metrics, and the job list.

### 3. Write a new flow and validate it

> Write a Fanny flow that signs in, opens the Board, searches "Boiler" and
> checks that Pump disappears. Run it before saving it.

**Tools:** `fanny_outline` / `fanny_step` to discover keys → `fanny_run` with
`json` → `fanny_report`

```json
{
  "json": "{\"flows\":[{\"id\":\"search_boiler\",\"name\":\"Search boiler\",\"steps\":[{\"id\":\"sign_in\",\"action\":\"ui.runFlow\",\"params\":{\"flowId\":\"sign_in\"}},{\"id\":\"search\",\"action\":\"ui.enterText\",\"params\":{\"key\":\"searchField\",\"text\":\"Boiler\"}},{\"id\":\"pump_gone\",\"action\":\"ui.waitUntilGone\",\"params\":{\"key\":\"jobPump\",\"timeoutSeconds\":5}}]}]}"
}
```

Fanny lints the catalog before running it, and `fanny_report` returns the
outcome of each step. Once it passes, ask the agent to save it under
`example/assets/dev_flows/` and to check it:

```sh
dart run fanny:fanny_lint assets/dev_flows
```

> [!TIP]
> Reuse fragments with `ui.runFlow` (such as `sign_in`), and reset state with an
> `app.*` handler (such as `app.resetBoard`) so the flow runs from any screen.
> Before saving, run it once more from the sign-in screen.

### 4. Diagnose a failed flow

> The flow `find_job` failed. Find out why and propose the fix.

**Tools:** `fanny_run` → `fanny_report` (`format: "failure"`) → `fanny_outline`
→ `fanny_close`

A failing step keeps Fanny's exact finder error and never shortens it. The
agent can tell "nothing matched" apart from "matched, but hidden or ambiguous":

```text
Timed out after 5s waiting for key=signInBtn (exists=0, visible=0, needed visible index 0, nearMiss=no match)
```

When no widget matches, the JSON report can include a deterministic
[`selectorRepair`](https://github.com/lovemydocs/fanny/blob/main/doc/reference.md),
a ranked candidate plus the patched step. The agent compares it with the live
outline, edits the flow and re-runs it. A failed run leaves the HUD up for a
human, so the agent finishes with `fanny_close`.

### 5. Run the regression

> Run every Run All flow and summarize failures.

**Tools:** `fanny_run_all` → `fanny_report` (`format: "batch"`)

`fanny_run_all` returns when the batch starts. The agent polls the batch report
until it finishes, then lists the failing flows and the step each one stopped
on. Use `only: "sign_in,find_job"` for a subset. Fanny still requires
`confirm: true` for flows marked as mutating, and the bridge never confirms on
your behalf.

### 6. Record a flow by hand, then polish it

> Start recording. I'll do the journey myself. Then turn it into a clean flow.

**Tools:** `fanny_recording` (`start` → `stop` → `latest`)

You tap through the app while it records. `latest` returns the recorded catalog,
and the agent rewrites it into a maintainable flow: it adds `ValueKey`
finders, an `expect`, a `ui.runFlow` for sign-in and stable ids. See
[recording](https://github.com/lovemydocs/fanny/blob/main/doc/recording.md).
Only real pointer input is recorded, so text the agent types itself is not
captured.

### 7. Visual review with screenshots

> Take a screenshot of the Schedule tab and tell me if anything overflows.

**Tools:** `fanny_step` (`ui.tap` `navSchedule`) → `fanny_shot`

`fanny_shot` returns the live frame as MCP image content, so a multimodal agent
can comment on layout, contrast or truncated text. For a repeatable check,
turn what it found into a flow, as Field Desk's `audit_overflow` does.

### 8. Read-only exploration

> (No `--allow-mutations`.) What is on screen and which flows exist?

**Tools:** `fanny_ping`, `fanny_outline`, `fanny_catalog`, `fanny_report`,
`fanny_shot`, `fanny_recording` (`status`/`latest`)

This is the safe default for a shared device or a demo build. If you ask for an
action, `fanny_ping` lets the agent explain why it can't act and what to
change:

```json
"bridge": { "mutationsAllowed": false, "hint": "Add --allow-mutations to the MCP server arguments to enable fanny_step, fanny_run, fanny_run_all and fanny_close." }
```

## Tools

| Tool | Mode | Purpose |
| --- | --- | --- |
| `fanny_ping` | read | Fanny protocol, actions, flows, and the bridge's mode and URI source |
| `fanny_outline` | read | Live widget outline (`compact` by default, or `raw`) |
| `fanny_catalog` | read | Available flows and their mutation flags |
| `fanny_report` | read | Latest or in-progress report: `json`, `failure`, `junit`, `cucumber`, `batch` |
| `fanny_shot` | read | The live frame as an MCP image |
| `fanny_recording` | read / write | `status`, `latest`; `start` and `stop` with `--allow-mutations` |
| `fanny_step` | write | One action (`action`, `params`) and an optional stable snapshot |
| `fanny_run` | write | Start one flow by `flowId`, or from inline catalog `json` |
| `fanny_run_all` | write | Start the Run All batch, or the flows in `only` |
| `fanny_close` | write | Close the HUD after reading a failed run |

`fanny_run` and `fanny_run_all` acknowledge the **launch**, not the result. Poll
`fanny_report` for the final status.

## Safety

- **Read-only by default.** Write tools are neither advertised nor dispatched
  without `--allow-mutations`.
- **Fanny keeps its own guards.** A flow marked as mutating still requires
  `confirm: true`. Fanny never gates on build mode, so you decide which builds
  call `registerFannyServiceExtensions()`.
- **Loopback only.** Accepted hosts are `127.0.0.0/8`, `::1`, and `localhost`
  when every resolved address is loopback. LAN addresses, `0.0.0.0` and other
  hosts are rejected. For a remote device, use a private tunnel that ends on
  local loopback.
- **The token stays local.** URI paths carry the VM Service auth token. They
  are never logged or returned by `fanny_ping`. Keep `.fanny-vm-uri` out of git.
- **No blind retries.** If the connection drops mid-action, the result is
  reported as *unknown* and the action is never retried. Reconcile the app state
  first.
- **Your data is on screen.** Outlines, screenshots, reports and recordings can
  contain visible app data. Use test builds and test accounts.

## Compact output and stable snapshots

`fanny_outline` and `fanny_step` default to `format: "compact"`. This is the
versioned **`fanny-outline/1`** format: a header, then one physical line per
widget. It keeps `type`, `text`, `label`, `key`, the order and any duplicates
exactly as Fanny reports them. The bridge never invents roles, coordinates or
element ids. Unrecognized rows are escaped, not guessed at, and truncation is
explicit (`… N more`). Use `format: "raw"` for Fanny's original response.

After a successful compact `fanny_step` that can change the screen, the bridge
does the following:

1. It waits **150 ms**, so it doesn't sample the old screen before navigation
   starts.
2. It samples every **200 ms** until two consecutive outlines match.
3. It gives up after **1.8 s** and marks the snapshot `timedOut`.

Read, assert and wait actions skip sampling. Pass `snapshot: true` to force it,
or `snapshot: false` to skip it. Skipping helps on screens with clocks,
counters or tickers, which never converge.

`timedOut` means only that two outlines didn't match within the budget. It does
**not** mean animations, network or background work are done.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `fanny_step` isn't listed | The server runs read-only. Add `--allow-mutations` and restart the MCP server |
| Cannot connect, or no URI | The app isn't running, or it was started without `--vmservice-out-file`. Check the path in `--vm-service-uri-file` |
| Works under `flutter run`, but not on the deployed web build | `ext.fanny.*` needs a VM Service. Compiled web builds served as files have none. Use `flutter run -d chrome` (DDC) |
| Snapshot `timedOut` and truncated | The screen is busy or very long. Call `fanny_outline` afterwards, or pass `snapshot: false` |
| `spawn dart ENOENT` in the client | `dart` isn't on the client's `PATH`. Use the absolute path to `dart` or to `fanny_mcp` |
| The app was restarted | Nothing to do. The bridge rereads the URI file and reconnects |
| HUD left on screen after a failure | Expected. Read `fanny_report`, then call `fanny_close` |

## Development

```sh
cd packages/fanny_mcp
dart pub get
dart analyze
dart test
dart pub publish --dry-run
```

`fanny_mcp` depends on [`dart_mcp`](https://pub.dev/packages/dart_mcp) and is
versioned and published independently of `fanny`. A release of one never
forces a release of the other.

**Learn more about Fanny:**
[README](https://github.com/lovemydocs/fanny#readme) ·
[Service extensions](https://github.com/lovemydocs/fanny/blob/main/doc/service-extensions.md) ·
[Action reference](https://github.com/lovemydocs/fanny/blob/main/doc/reference.md) ·
[Write a flow with AI](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-examples.md) ·
[Live demo](https://lovemydocs.github.io/fanny/)
