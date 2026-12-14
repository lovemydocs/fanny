# Fanny example

**Field desk** — job board driven by Fanny. Sign in, filter Open, drag
into Done; site, note, and mark done stay in the footer.

**UI** flows: login missing/wrong/success, finish a job with a hidden
subflow, search filter, `when` gates, site dropdown, dialog, Site
contacts (long-press lead, back). **Network** flows: DummyJSON catalog
and a JSONPlaceholder GET/POST session — each HTTP step shows its cURL
in the report.

Starts in **Follow** pace so the HUD is easy to watch.

Demo credentials: `ada@field.test` / `field-note`.

```bash
flutter run -d chrome
```

## Flows

| Id | Domain | Layer | What it shows |
| --- | --- | --- | --- |
| `login_missing` | auth | UI | empty fields → error text |
| `login_wrong` | auth | UI | wrong password → error text |
| `sign_in` | auth | UI | hidden fragment (credentials → laneOpen) |
| `finish_job` | board | UI | reset, sign-in, `ui.runFlow`, `when`, selectOption, enterText, dialog, readText |
| `add_job` | board | UI | hidden subflow with `$params` (scroll + drag) |
| `find_job` | board | UI | assertAbove, search Open for Boiler; pump filtered out; hideKeyboard on mobile only |
| `check_in_guest` | site | UI | sign-in, navigate, longPress, back, waitUntilGone |
| `ask_for_note` | board | UI | `ui.ask` / `ui.confirm` (`excludeFromRunAll`) |
| `load_catalog` | network | Network | DummyJSON fetch + stamp (cURL on the fetch) |
| `http_session` | network | Network | JSONPlaceholder GET user, GET posts, POST (cURL each step) |

Live demo: https://lovemydocs.github.io/fanny/
