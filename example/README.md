# Fanny example

Dark setlist board driven by Fanny: list scroll, drag, page scroll, `$vars`,
confirm, wait, and read.

**Network** flows fetch tonight's catalog over HTTP. **UI** flows drive the
board. Starts in **Follow** pace so the HUD is easy to watch.

```bash
flutter run -d chrome
```

Live demo: https://lovemydocs.github.io/fanny/
