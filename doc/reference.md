<!-- Linked from README.md. The reference for what a step can say. -->

# Flow reference

Every `ui.*` action Fanny registers, the finder parameters they share, the two
assertion hooks, the evidence a run keeps, the `$` expressions you can write
into any parameter, and every rule the linter can report.

Action-specific parameters (`dialogType`, `direction`, `placement`, `holdMs`,
`flowId`, …) are not listed here: they live in
[`schema/fanny-flow.schema.json`](../schema/fanny-flow.schema.json), which is
the authoritative list. Add the `$schema` line to a catalog and your editor
autocompletes all of them as you type.

## UI actions

`registerFannyUiHandlers` installs these `ui.*` actions:

| Action | Role |
| --- | --- |
| `ui.tap` | Tap a matched widget; after `ui.enterText`, a tap with the same `text` skips the field and prefers another match |
| `ui.waitFor` | Wait until a widget exists (optionally visible / enabled) |
| `ui.waitUntilGone` | Wait until a match disappears |
| `ui.assertAbove` | Fail unless `key` is drawn higher than `thanKey` |
| `ui.enterText` | Type into a text field |
| `ui.readText` | Read visible text under a match |
| `ui.selectOption` | Open a dropdown by `key`, then tap the item `text` |
| `ui.confirmDialog` | Wait for an app dialog (`dialogType`), tap primary or secondary |
| `ui.confirm` | Pause and ask the person Yes/No (`message`); No fails the step |
| `ui.ask` | Pause and ask the person for text (`message`); store with `extract` on `value` |
| `ui.scrollUntilVisible` | Scroll until a match is visible |
| `ui.drag` / `ui.swipe` | Pointer gestures; `ui.drag` accepts optional `placement`: `before`, `center`, or `after` |
| `ui.longPress` / `ui.doubleTap` | Extra gestures |
| `ui.auditScreen` | Report layout overflows / FlutterErrors on the current screen. Debug only in practice: Flutter reports an overflow from inside an `assert`, so profile and release find none. Keeps the first three framework errors; `failOnError: false` returns them without failing the step |
| `ui.hideKeyboard` | Unfocus the keyboard |
| `ui.back` | Pop the current route |
| `ui.runFlow` | Run another catalog flow by `flowId`; pass values with `$params` |

## Find widgets

| Param | Meaning |
| --- | --- |
| `text` | Visible text |
| `key` | `ValueKey` string |
| `type` | Widget type registered with `UiDriver.registerWidgetType` |
| `icon` | Name resolved by `UiDriver.iconResolver` |
| `label` | `Semantics.label`, or `Semantics.tooltip` when label is empty |
| `l10n` | Translation key resolved through `UiTextResolver.lookup`, instead of `text` |
| `below` / `above` | Nested finder |
| `enabled` | Wait until `UiDriver.enabledTest` returns true |
| `timeoutSeconds` | Give up after this many seconds |
| `exactText` | Match the whole string instead of a substring (default false) |
| `ignoreCase` | Compare text case-insensitively (default false) |
| `index` | Which match to drive when several answer the finder |
| `unique` | Fail unless exactly one widget matches |
| `withinKey` / `withinType` | Search only inside that widget's subtree |
| `scopeType` | Registered type whose subtree bounds the search, reported as `scope=` in a failure |

`confirmDialog` needs `dialogType` and `primaryType` (and `secondaryType`
when `button` is `secondary`).

## Assertions

`require` runs before the handler; `expect` runs on the step result. Both
use the same rule shape: a `path` and one or more of these, all of which
have to hold.

| Field | Passes when |
| --- | --- |
| `equals` | The value equals it |
| `notEquals` | The value does not equal it |
| `notEmpty` | The value is not null, `""`, `[]` or `{}` |
| `min` / `max` | The value is a number within the bound |
| `oneOf` | The value is one of the listed values |
| `contains` | The text holds it, or any entry of a list does |
| `matches` | The value's text matches the regular expression. A pattern Dart cannot read fails the rule and says so; `invalid-regex` catches it first |
| `message` | Replaces the generated failure text |

A `require` path is one `$vars` or `$steps[N]` token; an `expect` path is a
plain dotted path into the step's own result.

```json
{
  "id": "wait_done",
  "name": "Wait for Done",
  "action": "ui.waitFor",
  "params": { "key": "doneLabel", "visible": true },
  "expect": [
    { "path": "status", "equals": "ok" }
  ]
}
```

## Step deadlines

Nothing has one by default. A host handler that never returns wedges the
flow, the HUD, the batch and the gate, and the report says nothing, because
no step ever finished. Two ways to put a ceiling on it:

```json
{ "id": "sync", "name": "Sync", "action": "app.sync", "params": {},
  "timeoutSeconds": 20 }
```

```dart
UiFlowConfig.stepTimeout = const Duration(seconds: 30); // every step
```

The step's own `timeoutSeconds` wins. `ui.confirm` and `ui.ask` wait for a
person and never have a deadline — `ui.confirmDialog` is not one of them, it
drives the app's dialog itself.

The budget is read from the real clock and polled, never handed to
`Future.timeout`: a widget test drives a fake clock, where a timer-based
budget fires a few hundred pumps into a step that has taken no real time.
A CI gate is the obvious place to set one, since a wedged step there costs a
whole run; `fanny_gate --install` does not set it for you.

Dart cannot cancel a future, so the handler's work may still land after the
step gave up. The step is reported failed, naming the budget it passed and
how to raise it.

## Evidence

Each UI step stores a small PNG of the live frame. Open a finished step
(or a failure) to see those frames; failures also include a **Screen**
outline (keys, texts, labels). The live HUD does not show a filmstrip.
In Fanny flow, the execution header provides **JSON** (run summary, no
screenshots), **JUnit**, and—when a host export hook is registered—
**Cucumber**.

When a literal `ui.tap`, `ui.readText`, or `ui.waitFor` finder times out with
no matches, the JSON report may include a deterministic `selectorRepair` based
on visible, uniquely keyed widgets and similar key/text/label strings. Fanny
does not retry the action. A supplied type or icon narrows the candidates.
It includes an RFC 6902 `patch` and asset `target` only when the failed step
maps unambiguously to its original asset JSON and the replacement selector
resolves uniquely to the candidate; each patch is guarded by `test` operations.
Ambiguous or weak matches are omitted. In the HUD, **Apply & rerun** applies
that suggestion to a session copy of the flow — see
[Selector repair](selector-repair.md).


## Parameter interpolation

| Expression | Result |
| --- | --- |
| `$today` | `YYYY-MM-DD` for today |
| `$today+2d` | ISO date two days ahead |
| `$today-1d.day` | Day-of-month number (no padding) |
| `$today.month` / `$today.year` | Month or year number (no padding) |
| `$today.iso` | The same `YYYY-MM-DD` as bare `$today` |
| `$vars.field` | Value extracted earlier in the flow |
| `$steps[0].field` | Extracted field from step index `0` |
| `$timestamp` | One millisecond stamp, the same for every step in the run |
| `$params.field` | A value the calling `ui.runFlow` step passed, inside a `hidden` fragment |

Four rules, the same wherever a token is written — a step's `params`, a
`when` or `repeat` finder, a `require` path, or the `require` and `expect`
of a fragment:

- **A token ends at the first character that cannot be part of it**, so it
  can sit inside a longer string: `"user-$vars.id@example.com"` and
  `"Due $today.day"` both resolve. A dotted word right after one is read as
  part of the path, so write `$vars.email` and not `$vars.email.com`.
- **A string that is one token and nothing else keeps the value's type.**
  `"$vars.count"` is the number `3`; `"ref-$vars.count"` is the string
  `"ref-3"`.
- **A path reads inside the value**: `$vars.user.name` and
  `$steps[0].items[2].id` walk into an extracted Map or List. An `extract`
  key that itself contains a dot is still read whole first.
- **A value nothing wrote fails the flow**, naming the token, the step it
  was written in and what *is* available. A `require` path is the one
  exception: a missing value makes the rule fail with its own message,
  because "not there" is what a `require` exists to catch.

A `require` path has to be one whole token — the `require-path-token` lint
rule below says why. `expect` is the one that takes a plain path into the
step's own result.

Host handlers you register yourself (`app.*`) take whatever parameters you
give them; `extract` is what puts their result into `$vars`.

## Lint rules

`dart run fanny:fanny_lint assets/dev_flows` reads the catalogs without
starting the app. Every finding carries a stable kebab-case `rule` id, so you
can filter one you disagree with instead of matching on its message, and the
same ids come back from `FlowCatalogLint.run`, from the HUD's **Paste**, and
from the `lint` a service response carries.

**Errors** make the command exit `1`; **warnings** are printed and counted but
leave the exit code at `0`. With `--json` the whole list arrives as one object
with `ok`, `errors`, `warnings` and an `issues` array. Add
`--served <dir>` for catalogs the app [fetches instead of
bundling](host-hooks.md#flows-from-a-url): they are linted in the same run, so
a served flow may `ui.runFlow` a bundled one, and they are not expected under
`flutter: assets:`.

Twenty-one rules come from the linter itself
([`FlowCatalogLint.rules`](../lib/src/engine/flow_catalog_lint.dart)):

| Rule | | What it catches |
| --- | --- | --- |
| `catalog-shape` | error | The file is not an object, or has no `flows` array |
| `flow-shape` | error | A flow is not an object, or has no `id`, `name` or `steps` array |
| `step-shape` | error | A step is not an object, or has no `id`, `name` or `action` |
| `duplicate-flow-id` | error | The same flow `id` in two catalogs — `FlowCatalog.byId` resolves one of them, so `ui.runFlow` and **Run All** may pick the wrong one |
| `duplicate-step-id` | error | The same step `id` twice in one flow |
| `unknown-action` | error | Not a `ui.*` action, and not an `app.*` the host registered (only checked when the host's action list is known) |
| `missing-param` | error | A required param absent, or empty where empty is not allowed |
| `same-param` | error | Two params that have to differ hold the same value, such as `fromKey` and `toKey` |
| `missing-finder` | error | A UI step that names no widget: no `key`, `text` or `label` |
| `bad-enum-param` | error | A value outside the allowed set; the message names the fallback it would silently take |
| `repeat-on-runflow` | error | `repeat` on a `ui.runFlow` step, which does not support it |
| `unknown-param` | error | `$params.x` that the `ui.runFlow` step calling this fragment never passes |
| `unknown-var` | error | `$vars.x` that no earlier step extracts |
| `invalid-regex` | error | A `matches` pattern Dart cannot parse, so the rule can never pass |
| `require-path-token` | error | A `require` path that is not one whole token — it resolves to nothing, and before 1.6.0 it was compared as its own text, so `{"path": "status", "contains": "s"}` passed for the wrong reason. `expect` is the one that takes a plain result path |
| `unknown-flow-id` | error | `ui.runFlow` into an `id` nothing defines |
| `runflow-cycle` | error | A fragment already running in this chain calls itself again |
| `runflow-depth` | error | Nesting deeper than `fannyMaxRunFlowDepth` |
| `missing-direction` | warning | `ui.swipe` with no `direction`, so it swipes down |
| `tap-after-enter-text` | warning | A `ui.tap` on the text just typed, which re-focuses the field instead of hitting a button |
| `unused-fragment` | warning | A `hidden` flow nothing calls with `ui.runFlow` — hidden flows are not in the list, so nothing can run it |

Two more exist only in the command, because they are about files rather than
about a catalog that is already parsed:

| Rule | | What it catches |
| --- | --- | --- |
| `invalid-json` | error | A `*.json` under the folder that does not parse |
| `assets-not-declared` | warning | `pubspec.yaml` does not list the folder under `flutter: assets:`, so a build would not ship the flows |
