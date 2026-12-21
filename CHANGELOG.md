## Unreleased

- Missing `ui.tap`, `ui.readText`, and `ui.waitFor` targets can report a
  selector suggestion and guarded JSON Patch without retrying the action.

## 1.6.0

- **A step can say how long it may take.** `"timeoutSeconds": 20` on a step,
  or `UiFlowConfig.stepTimeout` for every step in the app, so a host handler
  that never returns is reported as a failed step instead of wedging the
  flow, the HUD, the batch and the gate. Nothing has a deadline until you set
  one; `ui.confirm` and `ui.ask` wait for a person and never get one.
- **Four more things `require` and `expect` can check:** `notEquals`, `max`,
  `oneOf` (a list of accepted values) and `matches` (a regular expression).
  A pattern Dart cannot read fails the rule and says so, and `fanny_lint`
  reports it as `invalid-regex` before anything runs.
- **Your own actions can say what they take.**
  `FlowHandlerRegistry.register('app.http', handler, spec: FannyActionSpec(…))`
  gives an `app.*` action a description, its required and optional params and
  the keys it returns. The linter then reports a step that leaves a required
  one out as `missing-param`, the same as for a `ui.*` step, and
  `ext.fanny.ping` answers with `actionSpecs` so a tool stops guessing.
  Entirely optional: a `register` without a spec behaves exactly as before.
- **One `$token` syntax, everywhere.** A token resolves wherever it is
  written, not only when it is the whole value: `"user-$vars.id@example.com"`
  and `"Due $today.day"` used to stay literal text. A path now reads inside
  the value — `$vars.user.name`, `$steps[0].items[2].id` — and a string that
  is one token keeps the value's type, so a lone `$params.count` reaches a
  handler as a number where it used to arrive as `"3"`. Those last two are
  what to check if a flow leaned on the old behaviour. A token nothing wrote
  now fails naming the token, the step it was written in, and what *is*
  available.
- **New lint rule `require-path-token`.** A `require` path has to be one
  whole token, `$vars.x` or `$steps[N].y`; a plain path was compared as its
  own text, so `{"path": "status", "contains": "s"}` passed for the wrong
  reason. The linter now says so, and at run time such a rule fails instead
  of passing. (`expect` is the one that takes a plain path into the step's
  result.)
- **One Fanny, everywhere.** Fanny's own chrome is fixed: the same light
  panel, HUD and dialog in every app it is opened in. **Removed:**
  `FannyTheme` (use `FannyPalette`), its fifteen color overrides and
  `apply()`, the dark `terminal` preset with `setPreset` / `presetNotifier` /
  `FannyThemeBuilder`, and the `dialogBuilder` hook with `FannyDialogSpec` —
  a host calling any of them will not compile. Your dialog still matters to a
  flow as a *target*: register it with `UiDriver.registerWidgetType` and add
  it to `UiDriver.dialogTypeNames`, which is what `ui.confirmDialog` names.
- **Run the whole catalog from outside the app.** `ext.fanny.runAll` starts
  the same set the HUD's **Run All** button runs, or the ids you name with
  `only=a,b,c`, and `ext.fanny.report` with `format=batch` says how far in it
  is and what has failed so far — while it runs.
- **One command writes your CI gate.** `dart run fanny:fanny_gate --install`
  writes the widget test that makes your flows fail the build, into your own
  `test/` folder, with the five things a widget test gets wrong by default
  already handled.
- **A flow says where it came from.** Flows the host handed over through
  `FannyAssets.extraCatalog` carry a chip in the list, and opening a flow
  names its origin under the title. Name the chip with
  `FannyAssets.extraCatalogLabel` — `Remote` for a catalog fetched from a URL.
- **Collect a run that failed.** `ext.fanny.report` reads the run the HUD is
  showing, so a script can pull the failure in front of it; poll its `status`,
  then `ext.fanny.close` to take the HUD down and start the next flow.
- `fanny_lint --served <dir>` lints the catalogs you host next to the ones you
  bundle, in one run.
- New docs:
  [Flows from a URL](https://github.com/lovemydocs/fanny/blob/main/doc/host-hooks.md#flows-from-a-url),
  with a catalog this repo hosts on GitHub; the skills know the gate, hosted
  catalogs and `close`.

## 1.5.0

- `UiFlowConfig.captureFailureScreenshots`, so a failed step can report itself
  where no one is looking. A failure captures a PNG, and capturing a frame
  never completes under a widget test's fake clock, so under `flutter test`
  the failing step hung until the harness timeout instead of naming itself.
  True by default; a gate sets it false and still gets the finder, the
  candidates and the screen outline.
- A Cucumber report carries the calls each step made, as a plain-text
  attachment per step, wherever `FlowTraffic.capture` is wired. They lived in
  the HUD only, which is the one place the report exists to replace.
- An exported report is signed with the version that produced it. It had said
  1.1.0 since 1.1.0.
- `FlowCatalogLoader` is exported, so something other than the runner page can
  load the catalog — a test that runs the flows needed a `src/` import.
- New page:
  [Run your flows in CI](https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md):
  a widget test drives your catalog under `flutter test` and fails the build on
  a failed step, with no new API and no device. `doc/host-hooks.md` now
  documents `FlowTraffic.capture` as the hook it is, including that a recorded
  command carries the request's headers, authorization token included.

## 1.4.0

Driving `ext.fanny.*` against the running example for the first time found
five bugs the unit tests could not reach, four of them on the two paths that
need a live widget tree.

- `run` and `recording start` reach the Overlay again. The context Fanny finds
  by walking the tree *is* the Overlay, and `Overlay.of` only looks at
  ancestors, so every launch from the service threw "No Overlay widget found".
- `started: true` now means started. Both answered it without waiting for the
  launch, so a failure a microtask later was reported as a success the caller
  then polled for forever.
- The catalog loads for a caller who never opened Fanny. It was loaded by the
  runner page, so `run` answered "No flow" with the whole asset folder unread;
  `FlowCatalogLoader` is now shared by the page and the service.
- `ext.fanny.recording` with `action=stop` stops even when the clipboard
  refuses the copy, which a browser tab without focus does. It used to leave
  the recording armed and every later run answering "Fanny is recording". The
  chip keeps its retry: `UiFlowLauncher.stopRecording(copyToClipboard: false)`
  is the new way to end a session without the clipboard.
- `step` says when the finder was written next to `action` instead of inside
  `params`, instead of waiting fifteen seconds for an unspecified target.
- `tool/service_smoke.dart` drives the whole surface against a running app,
  with no package dependency.
- The example opens on the flows. **Automations** is the first thing in the
  sign-in panel instead of a ghost icon beside the heading, and the README
  says what the buttons are actually called: **Automations**, then **Run All**
  or a flow and **Run**.
- Every link in the README and the changelog is absolute. pub.dev drops a
  relative markdown link instead of resolving it, so the whole Documentation
  table read as plain words on the package page while it worked on GitHub. A
  test now keeps those two files absolute and still checks each target
  exists.
- The docs no longer claim a web build has no VM Service. That is true of a
  compiled build served as files; under `flutter run -d chrome` the debug
  compiler keeps the handlers and `ext.fanny.*` answers normally.

## 1.3.0

- `registerFannyServiceExtensions()` exposes `ext.fanny.*`, so a tool can read
  the screen, run one step or a whole flow, and collect the report over the
  Dart VM Service. It registers in every build mode; the host decides by
  calling it.
- `dart run fanny:fanny_context` harvests the finders, widget types, `app.*`
  handlers and fragments out of the source — including a key the app passes
  through a wrapper's own parameter, which no grep finds.
- `dart run fanny:fanny_lint --json`, for a tool rather than a person.
- `FlowRecordArchive` keeps the last recording, and `ext.fanny.recording`
  drives **Record**.
- Two host hooks: `UiDriver.controlTest` and `UiDriver.dialogRouteTest`, for a
  design system or for the standalone `material_ui` / `cupertino_ui`.
- Three more skills — `fanny-setup`, `fanny-host-hooks`, `fanny-migrate` —
  which `dart run fanny:fanny_skill --install` now installs together.
- Fixed: a clipboard copy that threw used to lose the recorded catalog.
- The README is an overview; the detail moved into [`doc/`](https://github.com/lovemydocs/fanny/tree/main/doc).

## 1.2.0

- **`dart run fanny:fanny_lint` checks a catalog without starting the
  app.** Until now a bad flow only told you so at run time, and each
  attempt cost a restart: an unregistered action surfaced when the catalog
  loaded, an unknown `flowId` and a missing param only when the step ran,
  and a finder that named nothing only in the HUD. The linter reports all
  of those up front, plus the ones nothing used to report at all — a
  `$vars` no step extracts, a `$params` the caller never passes, a
  `ui.runFlow` cycle, a duplicate id, and a `direction` or `button` typo
  that silently falls back to `down` or to the primary button. It exits
  non-zero, so it drops into CI next to `flutter test`. The same checks
  now run behind the HUD's **Paste**, which reports what it found instead
  of accepting the catalog quietly.
- **`skills/fanny-flow` writes a flow from the project.** A Claude Code
  skill that fills in the blanks the README prompt asks a person to paste
  by hand: it reads the app's `ValueKey`s (including the ones built from a
  variable, which a quote-anchored grep misses), `registerWidgetType`
  names, `app.*` handlers and hidden fragments out of the source, writes
  the catalog and runs the linter before handing it back. It also pushes
  the two things a recorded flow never has — an `expect` that asserts the
  result, and `mutates` / `excludeFromRunAll` so the flow is safe in
  **Run All** — and, after saying what it is about to change, offers to
  add a `ValueKey` a control is missing or the `app.*` setup handler the
  journey needs, rather than working around either in JSON.
- **`dart run fanny:fanny_skill --install`** installs that skill into
  `.claude/skills/`. It locates its own copy in the pub cache, so there is
  no path to look up; run it without `--install` to see what the skill
  does first.
- **[`doc/ai-flow-examples.md`](https://github.com/lovemydocs/fanny/blob/main/doc/ai-flow-examples.md)** walks four
  journeys against the example app end to end: the ask in plain words, the
  harvest commands with their real output, the catalog that comes back,
  and the linter's verdict — including a step that misses, the HUD report
  that explains it, and the one param that fixes it. A test lints every
  catalog the doc shows, so the examples cannot rot.
- The README leads the AI section with the two routes side by side —
  Claude Code in one command, or the prompt in any chat — instead of
  mentioning the skill in a footnote after the prompt. The prompt itself
  is unchanged and still works with any model.
- `doc/ai-flow-prompt.md` is now the authoritative copy of that prompt.
  The README embedded it twice; a test keeps the README block, the skill's
  copy and the action list in step with `registerFannyUiHandlers`, so the
  prompt can no longer tell a model about actions Fanny does not have.
- The schema documents 15 params the runner already honoured —
  `fromKey`, `toKey`, `placement`, `direction`, `dialogType`,
  `primaryType`, `secondaryType`, `button`, `thanKey`, `flowId`,
  `holdMs`, `settleMs`, `textIndex`, `scopeType` and
  `ignoreWhileLoading` — so editors autocomplete the params that are
  easiest to get wrong.
- `FlowHandlerRegistry.registeredActions` exposes the registered action
  names, and `fannyUiActions` names them as data for tooling.

## 1.1.0

- **Back to app** leaves Fanny without copying anything. **Copy screen
  outline** still copies the host screen's keys, text, and labels. Neither
  action requires resetting a finished run.
- **Cucumber Messages export.** `FlowCucumberReport.forRun` / `.forBatch`
  render a run as Cucumber Messages NDJSON, with the `before` and `after`
  PNGs of failed and blocked steps attached. Feed the file to the Cucumber
  HTML Formatter to see the screen that actually appeared, without the
  device. The clipboard reports are unchanged and still carry no payloads.
- The example includes a manual flow that fails on purpose to demonstrate
  before/after screenshots and Cucumber export.
- **The run outlives the HUD.** `FlowRunArchive` keeps the last run (or
  Run All batch) whichever way the HUD was dismissed. **Close** used to
  tear down the overlay and take the run with it, which put the reports
  out of reach exactly when someone wanted them; Fanny flow now re-opens
  the archived run instead. Only the latest run is kept, screenshots
  included — call `FlowRunArchive.clear()` to drop it.
- The Fanny flow execution header gained **JUnit** and **Cucumber** links
  beside the existing Copy and cURL ones, so the exports live on a surface
  that persists rather than only on the HUD. It also exposes the JSON run
  report.
- **Export Cucumber (N)** exports flows with results in the current
  filtered list. The **Run All** summary exports just that batch.
- Fixed a Flutter Web report crash caused by unstable flow hashes when
  steps contained map values.
- Flow selection keeps its tap feedback, and runner actions and result
  counts wrap instead of overflowing in narrow panes.
- The example registers `exportRunFile` (`example/lib/export/`): a browser
  download on web, a temp file elsewhere, behind a conditional import so
  the web demo still builds.
- New optional host hook `UiFlowConfig.exportRunFile(fileName, bytes)`.
  Fanny builds the bytes and never touches the file system, so the package
  stays dependency-free; the host writes, shares or uploads. Cucumber
  export in Fanny flow and the Run All summary appears only when the hook
  is registered.
- The HUD is focused on execution controls and **View results**; report
  copying and Cucumber export are available from the persistent Fanny flow
  results panel instead.

## 1.0.1

- README / pub.dev banner refreshed (phone HUD, flow JSON, cURL).

## 1.0.0

First stable release. The public API (`FlowRunnerPage`, `UiDriver` host
hooks, `UiFlowConfig`, `FannyAssets`, the JSON catalog schema) is what
we run in production and is now covered by semver: breaking changes wait
for 2.0.0.

- Example reborn as a multi-screen **Field desk**: responsive shell
  (rail / bottom bar), dashboard, board, job detail, schedule, inbox,
  settings, and its own design system (`AppButton`, `AppCard`,
  `AppDialog`, `AppLoader`, …).
- The example now wires every host hook: `registerWidgetType` per button
  variant, `buttonTapResolver`, `enabledTest`, `loaderTest`,
  `iconResolver`, `UiTextResolver.lookup` (en / es),
  `FannyTheme.apply(dialogBuilder:)`, `FannyAssets.extraCatalog` and
  `UiFlowConfig.resetToHome`.
- Eleven new flows cover `repeat` (times / whileVisible), `retry`,
  `continueOnFail`, `alwaysRun`, `when.skipGroup`, `ui.auditScreen`,
  `ui.swipe`, finders by `icon` / `l10n` / `label` / `below` /
  `enabled`, and `$today` / `$timestamp` / `$steps[n]`.
- Settings ships an **automation lab** (broken layout, flaky sync,
  offline, host catalog) so failure paths are reproducible on demand.
- Schema: `$schema` is accepted at the catalog root (the README asked
  for a line the schema rejected), plus `l10n` and `failOnError`.
- `ui.readText` and `ui.enterText` now resolve `l10n` keys like every other
  finder-taking action. `ui.readText {"l10n": ...}` used to wait on an empty
  finder and time out with `(unspecified)`.
- Visibility: a hit that lands on an **ancestor** of the target is no longer
  reported as `covered`. A large box whose content is centered (an empty
  state, a card) could fail `visible: true` when the HUD happened to sit
  over the centre probe point.
- Example: the `add_job` fragment drags with
  `repeat.whileVisible {key, withinKey: laneOpen}`, so a long-press the
  browser swallows is retried instead of leaving the next step to fail.
- The example opens in dark mode, and its app-bar action is now
  **Run automations** (**Automations** on phone widths). `theme_tour`
  sets light mode first, so tapping `darkModeSwitch` still turns dark
  *on* whatever the app state, and its cleanup restores the dark default.
- README: Quick start rewritten as five concrete integration steps for an
  app you already have (register handlers, declare the asset folder, push
  `FlowRunnerPage`, key the widgets, first flow) with a "what to wire
  next" table, and `dependencies` vs `dev_dependencies` spelled out.
  **Write a flow with a model** is now **Write a flow with an AI model**,
  with the two-minute loop spelled out and the models it works with named
  (any chat: Claude, ChatGPT, Gemini, Grok, Copilot, local).
  **Why Fanny** rewritten, plus **At a glance** with a table of contents,
  **What it does not do**, **Versioning and support**, and a
  [CONTRIBUTING.md](https://github.com/lovemydocs/fanny/blob/main/CONTRIBUTING.md).
- Example: the dashboard metric row forced an infinite height inside the
  scroll view (`CrossAxisAlignment.stretch` with no bounded height); it is
  wrapped in `IntrinsicHeight` now. `example/test/` covers the shell
  layout at both widths.

## 0.5.43

- `when.platform` (`ios` / `android` / `web`, …) to skip steps off-target.
- Step `expect` can assert on captured `curl` / `curlCommands`.
- `ui.assertAbove`: fail unless one key is drawn above another.
- Drop `flutter_localizations`; HUD stays English via SDK defaults.
- HUD drag clamps to the overlay box; an expanded panel no longer
  blocks moving the control bar to the top.

## 0.5.42

- Sober Field desk and Fanny chrome: flat surfaces, no icons, slate
  primary.
- Example **Find job**: the search field filters Open so Pump drops out
  and Boiler stays.
- Drag into Done accepts the drop: opaque hit targets and a longer hold.
- Demo GIF refreshed; README cache-bust is `?v=0.5.42`.

## 0.5.41

- Example **Field desk**: login (empty / wrong / success), Open/Done
  job board, Site contacts; flows `finish_job`, `login_*`, `add_job`.
- Demo GIF and README cache-bust updated for Field desk.
- Live HUD no longer shows a screenshot filmstrip; step PNGs remain in
  the finished step / failure detail (with Screen outline on failures).
- Synthetic `ui.drag` passes pointers through the HUD so drops land on
  the app under an expanded Follow panel.
- Run All / Run failed follow the same top-to-bottom order as the list
  (domains A–Z).
- Session **Paste** catalog, **Screen** outline copy, and host
  `FannyAssets.extraCatalog` merge (Host badge).

## 0.5.40

- README **Why Fanny**: who runs a flow, Flutter SDK as the only
  dependency, and production use across 30 countries.
- `ui.confirm` / `ui.ask` human prompts; example **Ask for note**.

## 0.5.39

- README: **Write a flow with a model** — why AI authoring is the
  convenient path, a copy-paste prompt with Fanny rules, a filled
  example for the demo setlist, and a four-point human check.
- Record is framed as the tap-through alternative.

## 0.5.38

- In-app recorder: **Record** on the flow list captures taps, long
  press, double tap, swipe, and typing into Fanny flow JSON.
- Stop copies a validated catalog to the clipboard; the chip stays if
  copy fails.
- README section **Record a flow**.

## 0.5.37

- JSON Schema for flow catalogs (`schema/fanny-flow.schema.json`).
- Finder param `label` matches `Semantics.label` (or tooltip).
- HUD can copy a JUnit XML report of the current run.
- README covers filmstrip evidence, `expect` / `require`, and `$schema`.

## 0.5.36

- Bust pub.dev image CDN cache for the README banner URL.

## 0.5.35

- README / pub.dev banner refreshed (Flutter focus mark, LoveMyDocs credit).

## 0.5.34

- Banner matches LoveMyDocs cream/brass styling; icon floats without
  a dark square plate. Mark is transparent for the same cutout.

## 0.5.33

- README banner (mark, Fanny, powered by LoveMyDocs) and pub.dev
  screenshots.
- Static analysis clean: null-aware `when`/`repeat`, Matrix4 APIs,
  BuildContext after batch runs.

## 0.5.32

- README mark and demo GIF use absolute URLs so pub.dev renders them.

## 0.5.31

- `ui.tap` with the same `text` just written by `ui.enterText` skips
  that field and uses another match.
- `ui.drag` accepts `placement`: `before`, `center`, or `after`.
  Omitted keeps the previous drop position.
- `ui.auditScreen` reports layout overflows on the current screen.
- README header with the package mark and pub.dev badges.

## 0.5.30

- HUD bar gives the flow name its own row (14px, two lines) and a
  full-height drag rail. Pace, pause, and stop sit on the next row and
  scroll sideways when they do not fit, so a narrow card does not
  overflow.

## 0.5.29

- Removes the Paper | Terminal switcher and its chrome bar from the
  flow runner. The host picks the preset with `FannyTheme.setPreset`
  (default remains paper).

## 0.5.28

- Hosts can set the live HUD surface opacity via
  `UiFlowConfig.configure(hudOpacity: …)` (0–1, default `0.62`).

## 0.5.27

- Optional `terminal` theme preset (Catppuccin Mocha, TUI chrome) beside
  the default `paper` look. Switch with Paper | Terminal in the runner;
  choice lasts for the session only.
- `FannyTheme` adds `surface`, `inset`, chrome tokens, and
  `FannyTheme.setPreset` / `presetNotifier` for live rebuilds.
- Console and HUD follow the active preset; host `apply` colors remain
  the paper snapshot.

## 0.5.26

- Flow list rows have a leading checkbox (on by default). Run All and
  Run failed only launch the checked flows, so a batch can skip ones
  the user unchecked. Manual flows stay off until filters narrow or
  the user checks them.

## 0.5.25

- `suspendOverlays` removes the HUD only when the scheduler is idle, or
  on the next post-frame callback (same rule as the highlight), so the
  entry is never torn down inside `InheritedElement.notifyClients`.

## 0.5.24

- `UiFlowLauncher.suspendOverlays` / `restoreOverlays` detach the HUD
  before a host locale rebuild and put it back afterward, so MaterialApp
  Localizations cannot assert on stale overlay dependents.

## 0.5.23

- HUD roots a full-screen `Stack` and anchors the chip with `Positioned`
  inside it, so the isolate shell above the entry cannot leave the HUD
  stuck at the top of the overlay.

## 0.5.22

- HUD `Positioned` stays a direct overlay child. `Localizations` (and its
  `Semantics`) sits inside the card, so the chip anchors to the bottom and
  no longer throws ParentData errors on each step.

## 0.5.21

- HUD overlays use a closed inherited shell (MediaQuery, selection,
  CupertinoTheme, fixed-`en` Localizations, Theme) and the nearest app
  Overlay so a host locale change cannot assert on MaterialApp.

## 0.5.15

- HUD keeps the position the user dragged it to across flow changes,
  batch runs, and highlight re-inserts.
- Demo GIF refreshed for the current setlist example.
- pub.dev topics aligned with UI-test discovery (`testing`, `ui-test`,
  `e2e`, `integration-test`, `automation`).

## 0.5.14

- Run All summary dialog is denser: no color stat cards, one verdict
  line with elapsed, and a compact list of every flow with layer,
  domain, step counts, duration, and failure detail.

## 0.5.13

- Example: `app.resetBoard` waits for frames and clears Setlist before
  refreshing Ideas, so Rehearse night no longer scrolls for Ember while
  it still sits in the setlist lane.

## 0.5.12

- HUD: translucent card (alpha 0.62), drag handle to move it, smaller
  on compact screens and collapsed by default on mobile. Still ignored
  by finders and hit-tests via `hudHitTestToken`.

## 0.5.11

- Example: no page scroll between lanes and publish; room dropdown;
  Door check-in flow; nested `ui.runFlow` / `when`; JSONPlaceholder
  session with per-step cURL via `FlowTraffic`.

## 0.5.10

- Timeout with `withinKey` / `withinType` and zero matches lists up to 8
  keys and texts under that parent, or `scope missing` when the parent is
  gone.
- Visible text matching normalizes NBSP and zero-width space (`exactText`
  stays literal).
- Timeout / hit reports prefer `registerWidgetType` names over minified
  `runtimeType` strings.
- Loading the catalog lists actions that are not in `FlowHandlerRegistry`
  (including nested `ui.runFlow`) before Run.

## 0.5.9

- Fix: the Run All summary (elapsed time and pass/fail) shows after UI
  flows. Portal pops Fanny before the run, so the old page context was
  already unmounted and the dialog was dropped. A single finished UI flow
  uses the same summary.

## 0.5.8

- Fix: a control under the expanded HUD stays visible to `ui.waitFor` and
  `ui.tap`. The hit path's Positioned and Overlay ancestors were counted as
  a cover, so Liberar-style buttons timed out as `covered`.

## 0.5.7

- Fix: `ui.scrollUntilVisible` with `withinKey` nudges the innermost
  scrollable under that key (nested lists). Clearer error when the target
  exists outside the scope.
- Example: `app.resetBoard` at the start of Build setlist so re-runs find
  Ember/Vinyl in Ideas again.

## 0.5.6

- Example: Network flow fetches a real HTTP catalog; UI flow scrolls a tall
  Ideas list, drags two tracks, publishes, and reads the Live label.
- Layer chip label: `mw` shows as **Network** (JSON layer id unchanged).

## 0.5.5

- Fix: `FlowRunnerPage` uses Fanny's light paper theme so a dark host
  `ThemeData` no longer washes out step nodes and canvas contrast.

## 0.5.4

- Example: dark setlist demo with drag, scroll, `$vars`, and Follow pace.
- `UiFlowConfig.resetPace` restores the pace from `configure` (demo stays
  slow across runs).

## 0.5.3

- Docs: live Flutter web demo on GitHub Pages
  ([lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/)).

## 0.5.2

- Fix: Run All summary dialog shows again when a host `dialogBuilder` is set.
  Rich `body` widgets no longer go through the host builder (text confirms
  still do).

## 0.5.1

- Docs: README comparison vs other UI tools, richer `example/` (save-profile
  UI flow + `app.stamp`), and a demo GIF.

## 0.5.0

- Removed `flutter_bloc`. `FlowRunnerCubit` is now a `ChangeNotifier` with the
  same `state`, `runFlow`, and `close` API. Host apps no longer need bloc to
  depend on Fanny.

## 0.4.0

- Host theming: set `FannyTheme` colors and an optional `dialogBuilder` so
  confirmation dialogs can use the app design system (defaults unchanged).

## 0.3.0

- Removed `freezed_annotation`. Flow models and runner state are hand-written
  with the same constructors and `copyWith` API.

## 0.2.0

- Removed the `dropdown_button2` dependency. Host apps that drive that widget
  must set `UiDriver.dropdownButtonTest` (and may still register the type with
  `registerWidgetType`).
- Documented `ui.*` actions, parameter interpolation, and host hooks in the
  README. Added library and public-API dartdoc.

## 0.1.1

- Relative date params: `$today+2d`, `$today-1d.day`, `$today.year`, and
  `$today.iso` resolve when interpolating step parameters.

## 0.1.0

- Initial release of the in-app JSON flow runner.
