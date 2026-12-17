<!-- Linked from README.md. The surface an agent drives, documented method by method. -->

# Let a tool drive the build

The routes above still hand the JSON back for a person to run. Register the
service surface and a tool can read the screen, try one step, start a flow and
collect the report by itself:

```dart
registerFannyUiHandlers(FlowHandlerRegistry.instance);
registerFannyServiceExtensions(); // ext.fanny.* on the Dart VM Service
```

| Method | What it answers |
| --- | --- |
| `ext.fanny.ping` | Protocol, loaded flows, registered actions, whether a run is in progress |
| `ext.fanny.outline` | The live screen as finder-ready rows — the same ones **Copy screen outline** copies |
| `ext.fanny.catalog` | Every flow with `hidden`, `mutates` and `excludeFromRunAll` |
| `ext.fanny.step` | One action against the live tree, no flow and no HUD. A miss answers with the outline |
| `ext.fanny.run` | Starts a flow (`flowId`, or a `json` catalog it lints first) and returns; it does not block |
| `ext.fanny.report` | The last run as `json`, `junit`, `failure` or `cucumber` |
| `ext.fanny.shot` | A PNG of the live frame |
| `ext.fanny.recording` | `status`, `start`, `stop` or `latest`: drive **Record** and collect the catalog it produced |

An agent reaches these through the Dart MCP server (`dart mcp-server`) with
its `vmService` tool: `connect`, then `callMethod` with the method name and
the `isolateId` from `getVM`. Service extensions are per isolate, so that id
is not optional. `FannyService.handle` is also public and transport-free, for
a host that wants to reach the same surface another way.

Two things worth knowing before you wire it:

- **It is a separate call, not a flag.** Adding a remote-control surface to an
  app is a decision, so Fanny leaves it to you and puts no build-mode switch
  in the way: it registers in debug, profile and release alike. What differs
  is whether anything is listening — a store release build and a web build
  serve no VM Service, so the registration is inert there.
- **`run` protects the flows you marked.** A flow with `mutates` or
  `excludeFromRunAll` needs `confirm=true`, so a tool cannot wipe your data
  because a model guessed a flow id.

