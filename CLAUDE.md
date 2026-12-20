# Working in this repository

Fanny is an in-app JSON flow runner for Flutter: a HUD drives the live widget
tree in the same isolate, flows are JSON under the host's `assets/`, and there
is no driver process and no test target. Two constraints shape everything else:

- **No dependency but the Flutter SDK**, and `dev_dependencies` is only
  `flutter_test` and `flutter_lints`. A new package is a last resort, not a
  convenience — prefer ~80 lines of `dart:io` to a dependency.
- **Nothing in `lib/` may be debug-only.** `registerFannyServiceExtensions()`
  registers in every build mode and stays a **separate call** the host makes;
  never auto-wire it, and never gate a feature on `kDebugMode`. The host
  decides.

## How changes land

- Branch from `main`, open a pull request, and let the maintainer merge it.
  Wait for CI before asking. `main` is always publishable; releases are tags.
- **Commits and pull requests ship under the maintainer's name.** Do not add
  `Co-Authored-By`, "Generated with …", or any other attribution trailer — it
  surfaces in GitHub's contributor list.
- A pull request that changes behaviour adds an entry under `## Unreleased` in
  `CHANGELOG.md`. Keep entries short and write them for someone depending on
  the package: runner, CI and tooling chores belong in the commit message, not
  the changelog.
- Public API additions are additive until a major. See *Versioning and
  support* in the README.

## Releasing

```sh
dart run tool/release.dart 1.6.0     # writes the version everywhere, then analyze + test
dart run tool/release.dart --check   # verifies the files agree, changes nothing
```

The version is named in five files — `pubspec.yaml`, the README install
snippet, the README image cache-bust params, `skills/fanny-setup/SKILL.md`,
and `FlowCucumberReport.fannyVersion`, which signs every exported report. The
script writes all five and renames `## Unreleased`; `version_sync_test.dart`
and a CI step fail if one is left behind. The script never touches git.

**The tag is the publish.** `git push origin vX.Y.Z` starts the pub.dev
workflow and cannot be undone, so it stays a human step, after the release PR
is merged and `dart pub publish --dry-run` reports 0 warnings.

## Guards, and how to add one

| File | Guards |
| --- | --- |
| `test/src/docs/version_sync_test.dart` | the five places a release bumps |
| `test/src/docs/schema_sync_test.dart` | `schema/fanny-flow.schema.json` against the parsers, the example catalogs, the `$id` |
| `test/src/docs/readme_links_test.dart` | links resolve, are absolute in README/CHANGELOG, anchors exist |
| `test/src/docs/lint_rules_sync_test.dart` | lint rule ids against `doc/reference.md` |
| `test/src/docs/ai_prompt_sync_test.dart` | the prompt copy the skill ships |
| `test/src/docs/gate_template_sync_test.dart` | `bin/fanny_gate.dart`'s output against the committed copy, and the traps it must keep handling |
| `example/test/flow_gate_test.dart` | every **Run All** flow, under `flutter test`, non-zero on a failed step |
| `.github/workflows/device.yml` | the same flows in a real browser, nightly, through `tool/device_gate.dart` |

**Break a new guard to prove it bites.** A test that has only ever passed
proves nothing; make it fail on purpose, read the message a stranger would
get, then revert. The same goes for a claim about output — run the thing and
paste what it actually printed, rather than what it plausibly prints.

A new action or parameter needs a row in `doc/reference.md` and an entry in
`schema/fanny-flow.schema.json`; a new field on a flow or step needs the
schema too, because editors validate against the published copy.

## Traps this codebase sets

**A widget test has a fake clock; Fanny has real async.** Three ways that
bites, all of them answered in `doc/ci-gate.md`:

- `UiFlowPace.follow` captures a filmstrip PNG before every tap and
  `layer.toImage` never completes under a fake clock, so a tap never returns.
  A test that runs flows must set `UiFlowConfig.pace.value = UiFlowPace.fast`.
- The failure path captures a PNG too. `UiFlowConfig.captureFailureScreenshots`
  is true by default and a gate sets it false, or the *failing* step — the one
  case a gate exists for — hangs instead of naming itself.
- Asset I/O (`rootBundle`, `FlowCatalogLoader.load()`) never completes inside
  `testWidgets`. Load in `setUpAll`, or `tester.runAsync`.
- Deadlines must come from a real `Stopwatch`: the driver deadlines on
  `DateTime.now()` while waking on `endOfFrame`, so counting pumped ticks
  gives a flow about three real seconds and looks exactly like a wedge.

**A failed run keeps the HUD up, and that is where the archive is written.**
`FlowRunArchive` is filled by `UiFlowLauncher.dispose()`, so a flow that fails
— the HUD stays up for the tester — is not in it. `ext.fanny.report` reads the
live run for that reason, and `ping`'s `isRunning` is `UiFlowLauncher.isActive`,
"the HUD is up", which is not "the flow is running". Poll the report's
`status`, then `ext.fanny.close`.

**`Overlay.of` searches ancestors only.** It cannot find the Overlay whose own
context you hold; `UiFlowLauncher.overlayFor` exists for that reason.

**A host catalog flow replaces the asset flow with the same id.** When testing
catalog behaviour against the example, pick a flow that exists only as an
asset — `loadHostCatalog` ships some ids that look like asset flows.

**pub.dev drops relative markdown links** instead of resolving them: the text
stays and the link disappears. README and CHANGELOG links must be absolute
`https://github.com/lovemydocs/fanny/blob/main/<path>`.

**`ext.fanny.*` answers on web only under DDC** (`flutter run -d chrome`), not
in a compiled build served as files. The example app is web only.

**`flutter test` answers every real HTTP request with 400 by design.** Hosts
that record traffic make their client swappable, as `exampleHttp` does, so a
flow is not failed by the socket.

## Layout

- `lib/src/cubit/` — `FlowRunnerCubit`, the whole run loop. No Material, no
  `BuildContext`, no Overlay: the HUD watches it, it does not drive it. That is
  what makes a `flutter test` gate possible.
- `lib/src/engine/` — the driver, handlers, catalog, lint, recorder, service
  extensions, `FlowTraffic` (an HTTP interceptor the host installs; the
  default does nothing).
- `lib/src/ui/` — the HUD, panels, and the report exporters.
- `lib/src/models/` — `FlowDefinition`, `FlowStep` and their `fromJson`. Each
  parser lives in its own `extension …Json on …`; `schema_sync_test.dart`
  reads those blocks, so keep the shape.
- `example/` — Field desk, the demo app, which wires every host hook. Its
  Fanny wiring is `wireFanny()`, reachable from a test, not buried in `main()`.
- `doc/`, `skills/`, `schema/`, `bin/` (`fanny_lint.dart`, `fanny_gate.dart`),
  `tool/`.

## Commands

```sh
flutter analyze && flutter test              # the package
cd example && flutter analyze && flutter test # the demo, including the flow gate
dart run fanny:fanny_lint assets/dev_flows    # the catalogs
dart run fanny:fanny_gate --stdout            # the gate the installer writes
dart run tool/service_smoke.dart <vm-uri>     # ext.fanny.* against a running build
dart run tool/device_gate.dart <vm-uri>       # every Run All flow on a real build
FANNY_GATE_ONLY=find_job flutter test test/flow_gate_test.dart
```
