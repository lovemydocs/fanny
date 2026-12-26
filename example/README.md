# Fanny example

**Field desk** — a small field-service app driven end to end by Fanny.
Sign in, triage the board, open a job, book a visit, clear the inbox, flip
the automation lab switches: every screen exists so a `ui.*` step has
something real to drive.

Tap **Run automations** in the app bar to open the flow runner. The app
opens in dark mode and in **Follow** pace, so the HUD is easy to watch
(Settings flips both). On the login screen, **Watch Fanny work** starts Run
all from the starter card (the sole Fanny entry there); **Break the app** on
that card or in the signed-in header opens the failure lab (broken layout,
flaky sync, offline) without hunting in Settings — see
[`doc/field-desk-demo.md`](../doc/field-desk-demo.md).
Demo credentials: `ada@field.test` / `field-note`.

```bash
flutter run -d chrome
```

Live demo: https://lovemydocs.github.io/fanny/

## Screens

| Tab | What a flow can do there |
| --- | --- |
| **Dashboard** | `metricOpen` / `metricDone` / `metricOverdue` counters, `refreshButton` + `syncStatus`, recent rows (`todayRow_*`, double tap stars a job) |
| **Board** | `searchField` filter, `laneOpen` / `laneDone` drag, `siteField` dropdown, `noteField`, `doneButton` → `AppDialog` → `doneLabel`, `siteButton` to the Site page |
| **Schedule** | ISO-labelled day strip (`day_0`…), `visitDateField`, `visitSlotField`, `visitRefField`, `bookVisitButton`, `visitLabel` |
| **Inbox** | rows with a shared `archiveMessage` label, `archiveAllButton`, `inboxCount`, `inboxEmpty` |
| **Settings** | language, dark mode, Fanny HUD preset, flow pace, and the **automation lab** (`brokenLayoutSwitch`, `flakySyncSwitch`, `offlineSwitch`, `hostCatalogSwitch`) |
| **Job detail** | `AppLoader` → summary, star by `icon`, `nextStepButton` checklist, `completeButton` that only enables when the checklist is done, Parts/History tabs, `photoStrip` |
| **Site** | `contactNameField`, `addContactButton`, long-press a row for `leadBadge_*`, `ui.back` |

## Host hooks wired in `main.dart`

The example ships its own design system (`lib/design/`) instead of bare
Material widgets, so it has to teach Fanny about it — the same work a real
app does once:

- `UiDriver.registerWidgetType` for `AppButton`, `AppPrimaryButton`,
  `AppSecondaryButton`, `AppDialog`, `AppCard`, `AppChip`, `AppField`,
  `AppNavButton` (one matcher per button variant, so `ui.confirmDialog` can
  tell primary from secondary)
- `UiDriver.buttonTapResolver` → the component's own `onPressed`
- `UiDriver.enabledTest` → `{"enabled": true}` waits for `AppButton.isEnabled`
- `UiDriver.loaderTest` → steps settle only once `AppLoader` is gone
- `UiDriver.iconResolver` → `{"icon": "starFilled"}` resolves through `AppIcons`
- `UiTextResolver.lookup` → `{"l10n": "action.markDone"}` in English or Spanish
- `UiDriver.dialogTypeNames` → `finish_job` names `AppDialog` in
  `ui.confirmDialog`
- `FannyAssets.extraCatalog` → host-owned flows with a **Host** chip, or a
  **Remote** one when the catalog comes off a URL:
  `--dart-define=FANNY_CATALOG_URL=https://raw.githubusercontent.com/lovemydocs/fanny/main/example/remote_flows/field_desk_remote.json`
- `UiFlowConfig.resetToHome` → Run All starts each UI flow from the first tab

## Flows

| Id | Domain | What it shows |
| --- | --- | --- |
| `smoke` | general | shortest run: reset, sign in, read a counter (the host catalog overrides this id) |
| `guided_tour` | general | every tab, `ui.assertAbove`, `ui.auditScreen` on each screen |
| `dashboard_metrics` | dashboard | `extract`, `require` with `$vars` / `$steps[0]`, `expect` with `min` / `notEmpty` |
| `finish_job` | board | reset, `ui.runFlow`, `when`, `selectOption`, `AppDialog` confirm, `readText` |
| `add_job` | board | hidden subflow with `$params`: scroll, then drag with `repeat.whileVisible` so a swallowed gesture is retried |
| `find_job` | board | `assertAbove`, search filter, `waitUntilGone`, `when.platform` |
| `job_checklist` | board | `loaderTest` wait, `icon` finder, `repeat.times`, `{"enabled": true}`, nested `below` finder, `ui.swipe` |
| `offline_recovery` | board | forced failure, `retry`, `when.visible` + `skipGroup`, `alwaysRun` cleanup |
| `inbox_triage` | inbox | `repeat.whileVisible` with `max` over a semantics label |
| `schedule_visit` | schedule | `$today+2d` as finder and as typed text, `$timestamp`, `$today-1d.day` |
| `flaky_sync` | sync | `retry: 2` over a handler that fails twice → reported as flaky |
| `i18n_switch` | i18n | finds controls by `l10n` key in Spanish, `ignoreCase`, `alwaysRun` restore |
| `theme_tour` | theme | dark mode + Fanny terminal preset, audits in the dark |
| `audit_overflow` | quality | breaks the layout on purpose; the step that overflows fails with the framework error (`excludeFromRunAll`) |
| `ask_for_note` | board | `ui.ask` / `ui.confirm` — needs a person, so `excludeFromRunAll` |
| `check_in_guest` | site | navigate, `longPress`, `readText`, `ui.back`, `waitUntilGone` |
| `login_missing` / `login_wrong` | auth | error paths |
| `sign_in` | auth | hidden fragment: credentials → shell → Board tab |
| `load_catalog` / `http_session` | network | DummyJSON products + JSONPlaceholder with cURL on each step |
| `host_smoke` | general | only exists in the host catalog (Settings → Host catalog) |

**Run All** skips `ask_for_note` (needs typing) and `audit_overflow` (fails on
purpose), so a full run needs nobody at the keyboard.

## Automation lab

Settings has four switches the flows flip themselves. **Break the app** in
the header (and on the Watch Fanny work card) arms the first three and
launches the matching flow in Follow pace:

| Switch | Effect |
| --- | --- |
| Broken layout | overflows the screen so a step reports a `RenderFlex` error |
| Flaky sync | `app.flakySync` fails twice, then succeeds |
| Simulate offline | job detail and sync throw until it is off |
| Host catalog | feeds `FannyAssets.extraCatalog` (Host badge, and `smoke` is replaced) |

## Layout

```
lib/
  main.dart            handlers, host hooks, UiFlowConfig
  app/                 shell, responsive nav, theme, state, navigator
  design/              AppButton, AppCard, AppField, AppDialog, AppLoader, …
  features/            auth, dashboard, board, jobs, schedule, inbox, site, settings
  data/                job model, repository, host catalog, cURL client
  l10n/                en / es table behind UiTextResolver.lookup
```
