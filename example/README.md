# Fanny example

Dark setlist board driven by Fanny. Lanes scroll on their own; the page
footer (room, note, publish, live) stays on screen without a page scroll.

**UI** flows: compose tracks with a hidden subflow, `when` gates, room
dropdown, dialog, Door check-in (long-press VIP, back). **Network** flows:
DummyJSON catalog and a JSONPlaceholder GET/POST session — each HTTP step
shows its cURL in the report.

Starts in **Follow** pace so the HUD is easy to watch.

```bash
flutter run -d chrome
```

## Flows

| Id | Domain | Layer | What it shows |
| --- | --- | --- | --- |
| `build_setlist` | board | UI | reset, `ui.runFlow`, `when`, selectOption, enterText, dialog, readText |
| `add_track` | board | UI | hidden subflow with `$params` (scroll + drag) |
| `rehearse_night` | board | UI | one `ui.runFlow` that runs the whole board |
| `check_in_guest` | door | UI | navigate, longPress, back, waitUntilGone |
| `load_catalog` | network | Network | DummyJSON fetch + stamp (cURL on the fetch) |
| `http_session` | network | Network | JSONPlaceholder GET user, GET posts, POST (cURL each step) |

Live demo: https://lovemydocs.github.io/fanny/
