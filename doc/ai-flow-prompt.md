# Write a Fanny flow with an AI model

This file is the authoritative copy of the Fanny flow prompt, and the page
[`README.md`](../README.md#write-a-flow-with-ai) sends people to for route 2.
One other place carries a copy, so edit this one and run
`dart run tool/sync_flow_prompt.dart`:

- [`skills/fanny-flow/reference/flow-rules.md`](../skills/fanny-flow/reference/flow-rules.md)
  is a generated mirror, because the skill travels on its own into another
  repository where this file does not exist.
- `test/src/docs/ai_prompt_sync_test.dart` asserts that the action list
  here matches `fannyUiActions`, and that the mirror matches this file.

Describe the journey in plain words and let a model turn it into a flow
Fanny can run. It works with whatever you already pay for — Claude,
ChatGPT, Gemini, Grok, Copilot, a local model — because there is nothing
to integrate. Fanny runs JSON, and writing JSON from a description is
exactly what these models are good at.

The loop takes about two minutes:

1. With the app on the screen you care about, open Fanny and tap
   **Copy screen outline**. It copies every key, text and label on that
   screen.
2. Paste the prompt below into the chat, fill the blanks with what you
   just copied, and say what the flow should do.
3. Save the JSON under `assets/dev_flows/` and run it — or skip the file
   entirely: copy the JSON block and tap **Paste** in the flow list, which
   keeps it for this session only.
4. If a step misses, the HUD names the finder and lists the candidates it
   saw. Paste that back into the chat and the model fixes the step.

If you have an agent in your editor, [`skills/fanny-flow`](../skills/fanny-flow)
does steps 2 and 3 for you: it reads your keys, your registered types and your
`app.*` handlers out of the project, writes the catalog, and checks it with
`dart run fanny:fanny_lint` before you restart. Install it and the three other
bundled skills with `dart run fanny:fanny_skill --install` — see
[`skills.md`](skills.md) — and [`ai-flow-examples.md`](ai-flow-examples.md) for
four journeys end to end.

## The prompt

Copy the whole block into any chat. The model does not need this file or
the repo open.

<!-- begin:template -->
````text
Write one Fanny flow catalog as JSON. A fenced json code block is fine.
No Dart, no tests, no other text.

Schema:
https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json

Shape to copy:

{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "example",
      "name": "Example",
      "layer": "ui",
      "steps": [
        {
          "id": "open",
          "name": "Open",
          "action": "ui.tap",
          "params": { "text": "Sign in" }
        }
      ]
    }
  ]
}

Rules:
1. Every flow has id, name, layer "ui", and steps. Every step has id,
   name, and action.
2. One finder per control: key (ValueKey) if given, else text (visible
   label), else label (semantics or tooltip). Add index only when that
   name matches more than once. No coordinates. No runtimeType. type
   only if it is listed under Registered types.
3. Allowed actions only: ui.tap, ui.doubleTap, ui.longPress,
   ui.enterText, ui.waitFor, ui.waitUntilGone, ui.readText,
   ui.selectOption, ui.confirmDialog, ui.confirm, ui.ask,
   ui.scrollUntilVisible, ui.drag, ui.swipe, ui.auditScreen,
   ui.assertAbove, ui.hideKeyboard, ui.back, ui.runFlow, plus any
   app.* listed below. Nothing else.
4. After ui.enterText, do not ui.tap the same text: that tap skips the
   field.
5. ui.drag needs fromKey and toKey. ui.swipe needs direction (up, down,
   left, right). ui.confirmDialog needs dialogType and primaryType.
   ui.confirm / ui.ask need message; store ui.ask with extract on value.
   ui.assertAbove needs key and thanKey.
6. Dates: $today, $today+2d, $today-1d.day. A value from an earlier
   step: extract then $vars.name, which also works inside a longer
   string ("Note for $vars.name") and reads into it ($vars.user.name).
7. require runs before the action. expect checks the result (including
   curl / curlCommands from FlowTraffic). Fields: path, equals,
   notEquals, notEmpty, min, max, oneOf, contains, matches (a regex),
   message. when may use platform (ios, android, web, …) and/or
   visible / notVisible.
8. Do not add a step you cannot name with key, text, or label. Do not
   invent waits: the finder already waits.
9. If a blank says none, do not invent that kind of step.
10. If you can read the project, take keys and labels from the file. If
    you cannot, use only what is pasted below.
11. A reusable fragment is another flow with hidden true. The parent
    calls it with ui.runFlow and flowId. Inside the fragment,
    $params.name is the value the parent passed.

Fill these blanks (use none when empty):

Journey:
<what happens, in order>

Labels and ValueKeys:
<paste Screen output, or write: read the open file>

Registered types:
none

App handlers (id and what they return):
none

Fragments to call with ui.runFlow:
none
````
<!-- end:template -->

If the model explains instead of answering, send only: `JSON only.`
## Fill the blanks from the project

The blanks above are four greps and a judgement call. One command does both:

```sh
dart run fanny:fanny_context                       # whole app
dart run fanny:fanny_context --feature lib/features/inbox
dart run fanny:fanny_context --json                # for a tool, not a chat
```

It prints the prompt's own section names — **Labels and ValueKeys**,
**Registered types**, **App handlers**, **Fragments** — filled from the
source, so the output pastes straight under your **Journey**. It also reports
what a grep cannot: which keys are actually finders.

```text
  archiveAllButton   (lib/features/inbox/inbox_page.dart:48)
  navInbox   (lib/app/app_nav.dart:34, via navKey:)
  # Built from a variable: a real finder, but trace it to its literal first.
  #   item.navKey   (lib/app/app_nav.dart:87) — literals resolved above
  # Built from run-time data: NOT usable as a finder. Name the container or a stable sibling.
  #   inboxRow_${message.id}   (lib/features/inbox/inbox_page.dart:77)

App handlers (id and what they return):
  app.resetBoard -> {status, count}
  app.suggest -> {title}
```

`navInbox` is the case a grep misses entirely: the app writes
`ValueKey(item.navKey)` in one file and `navKey: 'navInbox'` in another, so
the literal never appears inside a `ValueKey(` call. The same goes for a
design system that keys its fields from its own parameter —
`AppField(fieldKey: 'emailField')`. A parameter is only read this way when
the app itself builds a key from it somewhere, which is what keeps an
`apiKey:` out of a block you are about to paste into a chat.

A handler whose map is built elsewhere says so instead of guessing, and one
that spreads another map says there are more keys than the source shows. What
it cannot know is what is on screen right now — a label loaded from the
network, a date, a name. That is still **Copy screen outline**, or
[`ext.fanny.outline`](service-extensions.md).


## Filled example (the Fanny demo)

Same prompt with the blanks filled for the example app. The expected
catalog is `example/assets/dev_flows/finish_job.json` plus the hidden
`sign_in` and `add_job` fragments.

<!-- begin:filled -->
````text
Write one Fanny flow catalog as JSON. A fenced json code block is fine.
No Dart, no tests, no other text.

Schema:
https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json

Shape to copy:

{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "example",
      "name": "Example",
      "layer": "ui",
      "steps": [
        {
          "id": "open",
          "name": "Open",
          "action": "ui.tap",
          "params": { "text": "Sign in" }
        }
      ]
    }
  ]
}

Rules:
1. Every flow has id, name, layer "ui", and steps. Every step has id,
   name, and action.
2. One finder per control: key (ValueKey) if given, else text (visible
   label), else label (semantics or tooltip). Add index only when that
   name matches more than once. No coordinates. No runtimeType. type
   only if it is listed under Registered types.
3. Allowed actions only: ui.tap, ui.doubleTap, ui.longPress,
   ui.enterText, ui.waitFor, ui.waitUntilGone, ui.readText,
   ui.selectOption, ui.confirmDialog, ui.confirm, ui.ask,
   ui.scrollUntilVisible, ui.drag, ui.swipe, ui.auditScreen,
   ui.assertAbove, ui.hideKeyboard, ui.back, ui.runFlow, plus any
   app.* listed below. Nothing else.
4. After ui.enterText, do not ui.tap the same text: that tap skips the
   field.
5. ui.drag needs fromKey and toKey. ui.swipe needs direction (up, down,
   left, right). ui.confirmDialog needs dialogType and primaryType.
   ui.confirm / ui.ask need message; store ui.ask with extract on value.
   ui.assertAbove needs key and thanKey.
6. Dates: $today, $today+2d, $today-1d.day. A value from an earlier
   step: extract then $vars.name, which also works inside a longer
   string ("Note for $vars.name") and reads into it ($vars.user.name).
7. require runs before the action. expect checks the result (including
   curl / curlCommands from FlowTraffic). Fields: path, equals,
   notEquals, notEmpty, min, max, oneOf, contains, matches (a regex),
   message. when may use platform (ios, android, web, …) and/or
   visible / notVisible.
8. Do not add a step you cannot name with key, text, or label. Do not
   invent waits: the finder already waits.
9. If a blank says none, do not invent that kind of step.
10. If you can read the project, take keys and labels from the file. If
    you cannot, use only what is pasted below.
11. A reusable fragment is another flow with hidden true. The parent
    calls it with ui.runFlow and flowId. Inside the fragment,
    $params.name is the value the parent passed.

Fill these blanks (use none when empty):

Journey:
Reset the board (signs out). Sign in with the hidden sign_in fragment.
Ask the app for a job note and keep it. Add Boiler by running the
hidden add_job fragment. If Gutters is visible, add it the same way.
Pick Oak St in the site dropdown. Type the suggested title into the
note field. Hide the keyboard. Tap Mark done. Confirm the dialog. Wait
until the Done label is visible and read its text.

Labels and ValueKeys:
emailField, passwordField, signInButton, flowsButton, navDashboard,
navBoard, navSchedule, navInbox, navSettings, searchField, laneOpen,
laneDone, jobBoiler, jobGutters, siteField, noteField, doneButton,
doneLabel. Site option text: Oak St. Dialog: AppDialog, primary
AppPrimaryButton, secondary AppSecondaryButton.

Registered types:
AppButton, AppPrimaryButton, AppSecondaryButton, AppDialog, AppCard,
AppChip, AppField, AppNavButton.

App handlers (id and what they return):
app.resetBoard signs out and clears Done. app.suggest returns
{ "title": "Boiler follow-up" }. Use that title as $vars.title.

Fragments to call with ui.runFlow:
sign_in, hidden. Enters ada@field.test / field-note, waits for
flowsButton, taps navBoard and waits for laneOpen. add_job, hidden. The
parent passes fromKey. The fragment scrolls that key inside laneOpen
(ui.scrollUntilVisible), then ui.drag from that key to laneDone. The
parent calls it twice, with fromKey jobBoiler and jobGutters. The
Gutters call has when.visible on jobGutters.
````
<!-- end:filled -->

## Before you save

Check the reply yourself. Do not trust the model:

1. The file starts with `$schema` and `flows`.
2. Every `action` is a `ui.*` from the list, or an `app.*` you really
   registered.
3. Every UI step has `key`, `text`, or `label`.
4. The flow `id` is renamed if it will sit next to other catalogs.

Or let the linter do 2 and 3 for you, plus the mistakes that only surface at
run time:

```sh
dart run fanny:fanny_lint assets/dev_flows
```

It reads the catalogs without starting the app and reports an action that is
not registered, a step that names no widget, a required param left out, an
unknown param, a `flowId` nothing defines, a `$vars` or `$params` nothing
provides, a duplicate id, a `ui.runFlow` cycle, and a `direction` or `button`
typo that would silently fall back to `down` or to the primary button. It
exits non-zero on an error, so it drops into CI next to `flutter test` — and
it is the one part of Fanny that belongs in a pipeline, since a run itself
needs the app on a screen. Every rule it can report, with the severity that
decides the exit code, is in
[`reference.md`](reference.md#lint-rules).
