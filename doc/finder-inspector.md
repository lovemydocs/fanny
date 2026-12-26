<!-- Linked from README.md. Live finder magnifier in the HUD. -->

# Finder inspector

While a flow HUD is on screen, tap **Inspect** (the loupe) in the header.
Fanny dims the app and waits for a tap. The next tap is absorbed by the
inspect overlay — the control underneath does **not** run its own handler —
and Fanny highlights that widget’s `RenderBox`.

## Candidates and uniqueness

The inspector card lists every useful finder for the tapped widget:

- `key` — nearest `ValueKey`
- `text` — visible label under the finger (or the sole text in the control)
- `label` — semantics label or tooltip
- `type` — a host-registered widget type (`UiDriver.registerWidgetType`)
- `l10n` — when `UiTextResolver.keyForText` can reverse the visible string

Each row shows a live uniqueness badge from Fanny’s real finder resolver:
**Unique** or **N matches**. Non-unique finders include `index` so a copied
step stays stable. The best unique candidate is selected by default; tap
another row to select it.

## Copy JSON steps

With a candidate selected, one-tap copy chips paste ready JSON for:

- `ui.tap`
- `ui.waitFor`
- `ui.readText`

The clipboard gets a small step object (`id`, `name`, `action`, `params`).
A brief **Copied** confirmation appears on the chip you pressed.

## Exit

Tap **Exit Inspect** on the HUD loupe, or the close control on the
inspector card. The overlay clears and the normal HUD returns.

On narrow phones the loupe stays in the scrolling action row so the header
does not crowd; pace and ghost controls hide until there is room again.
