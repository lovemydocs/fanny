---
name: fanny-flow
description: Write, fix or extend a Fanny flow catalog (JSON under assets/dev_flows/) for a Flutter app. Use when asked to automate a screen or journey, add/change/repair a Fanny flow or step, turn a described journey into a flow, or fix a step from a Fanny HUD failure report ("finder missed", "candidates it saw"). Reads the app's ValueKeys, registered widget types and app.* handlers from the source instead of asking; offers to add a missing ValueKey or app.* setup handler; validates with dart run fanny:fanny_lint.
---

# Writing a Fanny flow

Fanny runs JSON flows against the live widget tree. A flow is data, not
code, so the work is: gather the real finders out of this app, fix what is
missing in the app itself, write the catalog, and check it before the
person restarts anything.

`reference/flow-rules.md` holds the flow rules and a worked example. Read
it before writing JSON — it is the same prompt the Fanny README gives
people, and it is authoritative on shape, allowed actions and params.

What this earns over pasting that prompt into a chat: the blanks come from
the code, a missing key gets added instead of worked around, and the
result is linted before anyone restarts the app.

## 1. Find the catalog directory

Default is `assets/dev_flows/`. Confirm with:

```sh
grep -rn "FannyAssets.prefixes" lib/ ; ls assets/dev_flows/ 2>/dev/null
```

If the directory is missing, create it and make sure `pubspec.yaml` lists
it under `flutter: assets:` — otherwise a build will not see the catalog.
The linter warns about this.

## 2. Harvest the blanks from the project

The README prompt asks a person to paste these by hand. Do not ask: read
them. Scope the key hunt to the feature directory for the screen in
question rather than dumping the whole app.

```sh
# Finders on the target screen (keys are the stable choice).
# Match ValueKey( without the quote: plenty of keys are built from a
# variable, e.g. ValueKey(item.navKey), and a quote-anchored grep misses
# every one of them.
grep -rnE "ValueKey\(|Semantics\(|tooltip:" lib/features/<screen>/ lib/app/

# Design-system types usable as "type" / dialogType / primaryType
grep -rn "registerWidgetType(" lib/

# Host handlers callable as app.* steps, and what each returns
grep -rn "\.register('app\." lib/

# Reusable fragments to call with ui.runFlow, and the $params they expect
grep -rln '"hidden": true' assets/dev_flows/

# Translated UI: if this is wired, prefer {"l10n": "key"} over text
grep -rn "UiTextResolver.lookup" lib/
```

Read the files the keys come from. Two traps:

- A `ValueKey` alone does not say whether the widget is a button, a field
  or a label, and the rules forbid a step you cannot name correctly.
- An indirect key needs tracing to its literal. `ValueKey(item.navKey)`
  is a real finder, but the name lives in a list elsewhere — in the Fanny
  example, `navInbox` and its siblings come from `appNavItems`. A key
  built from runtime data (`ValueKey('row_${message.id}')`) is **not**
  usable: pick the container or a stable sibling instead.

Prefer `key`, then visible `text`, then semantics `label`. Use `type` only
for a name that `registerWidgetType` actually registers.

## 3. Offer to fill the gaps in the app

Two gaps are worth fixing in the app rather than working around in JSON.
Both change Dart, so: say what you are about to change and why, wait for
the person to agree, keep the edit to the smallest thing that works, and
run `flutter analyze` after. Never restructure or rename anything beyond
the change you named.

### A control with no stable finder

Keying is meant to be incremental — key the screen you are automating now.
When a control has no key, adding one beats falling back to a `text`
finder that breaks on the next copy change or translation:

```dart
FilledButton(key: const ValueKey('signInButton'), …)
```

Add the key, use it in the step, and list the widgets you touched. Fall
back to `text` or `label` only when the person declines, or when the
widget lives in a package they do not control.

### Setup the journey needs

A journey that starts from a state — an inbox with three messages, a
signed-out app, a job that fails to load — needs a handler, not a long
prelude of taps that can break anywhere along the way. If no `app.*`
handler covers it, propose one:

```dart
FlowHandlerRegistry.instance.register('app.seedInbox', (params) async {
  final count = (params['count'] as num?)?.toInt() ?? 3;
  // … put the app in that state …
  return {'status': 'ok', 'count': count};
});
```

Return something worth asserting on — a count, an id, a status — so the
step can carry an `expect` and later steps can `extract` from it. A
handler that returns `{'ok': true}` tells a failing flow nothing.

## 4. Ask only for what the code cannot say

The journey is the one blank that is genuinely the person's: what happens,
in order. If their request already says it, do not ask again. Ask when the
journey is ambiguous about an assertion ("and then it works" — what should
be visible?), or when two plausible screens match.

If nobody can describe the screen and the source does not give you usable
finders, say so and point at **Record**: the person taps through the app
and Fanny writes the steps, which you can then tighten with keys and
assertions.

## 5. Write the catalog

Follow `reference/flow-rules.md`. Keep `$schema` at the top so the
person's editor autocompletes params.

Save one journey per file under the catalog directory, named after the
flow id. When adding to an existing catalog, match the ids and style
already in that file.

### Make it assert something

A flow of taps that checks nothing passes while the app is broken. This is
the main thing a written flow has over a recorded one, so do not skip it:

- End on a `ui.waitFor` or `ui.readText` of what the journey was *for*,
  not on the tap that triggered it.
- Put `expect` on handler steps: `{"path": "count", "min": 1}`.
- Assert the result, not that a button exists.
- Where the app has empty, error or loading states, assert the
  transition: `ui.waitUntilGone` on the loader, then `ui.waitFor` on the
  content. You can see those states in the source even though they are not
  on screen — use that.

### Set the flow metadata

- `domain`: the feature, so the list groups it with the flows already
  there.
- `mutates: true` when it changes data the next flow would see.
- `excludeFromRunAll: true` when it must not run unattended — it signs
  out, wipes data, waits on a human (`ui.confirm` / `ui.ask`), or leaves a
  debug flag set. Check what the other flows in the catalog mark.

## 6. Validate before handing it back

```sh
dart run fanny:fanny_lint assets/dev_flows
```

Add the handlers you harvested in step 2 to also check `app.*` names:

```sh
dart run fanny:fanny_lint assets/dev_flows --app-actions app.resetBoard,app.suggest
```

It exits non-zero on an error. Fix and re-run until clean. It catches the
things that otherwise cost an app restart: an unregistered action, a step
that names no widget, a missing required param, a `flowId` nothing
defines, a `$vars` nothing extracted, a `$params` the caller never passes,
a `ui.runFlow` cycle, a duplicate id, and a `direction` or `button` typo
that silently falls back instead of failing.

A clean lint means the catalog is well-formed and self-consistent. It does
**not** mean the finders match real widgets — only a run can tell you that.

## 7. Hand it back honestly

Say which of these applies:

- A **new** asset file needs a full restart, not a hot reload.
- To try it without a restart, they can copy the JSON and tap **Paste** in
  the flow list, which keeps it for the session only.
- You changed Dart (which widgets, which handler).
- You could not verify the finders against a running app.

## 8. Fixing a failed step

When the person pastes a HUD failure report, it names the finder that
missed and lists the candidates actually on screen. That list is ground
truth and beats anything inferred from the source — a key may exist in code
but belong to a widget that is not built on that screen yet.

Change the one step the report names. Do not rewrite the flow. Re-run the
linter, and if the candidates show the screen was wrong rather than the
finder, say so instead of guessing another key.

## What this skill cannot do

- It cannot see the live screen: dynamic labels (an option loaded from the
  network, a date, a name) are invisible here. Ask, or have the person tap
  **Copy screen outline**.
- It cannot know which widget a registered `type` matches at run time.
- It cannot run the flow. A clean lint is not a passing flow.
- It can, unlike the outline, see keys for states that are not currently
  rendered — error, loading and empty states. A flow that asserts those is
  usually worth more than one that only covers the happy path.
