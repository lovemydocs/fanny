# Fanny flows written with AI: worked examples

Four journeys against the app in [`example/`](../example), end to end: the
ask in plain words, what gets read out of the code, the catalog that comes
back, and what the linter says about it. Every command and every piece of
output below was run against that app.

The first two have a reference answer you can diff against — a catalog the
Fanny authors wrote by hand and ship in `example/assets/dev_flows/`. If
what you get back is equivalent, it worked.

- [1. A screen that is already keyed](#1-a-screen-that-is-already-keyed)
- [2. A journey that needs setup, asserting a state you cannot see](#2-a-journey-that-needs-setup-asserting-a-state-you-cannot-see)
- [3. A step misses, and the HUD says why](#3-a-step-misses-and-the-hud-says-why)
- [4. A control with no key](#4-a-control-with-no-key)

---

## 1. A screen that is already keyed

### The ask

> add a Fanny flow that signs in and archives the whole inbox

### What gets read out of the code

Finders on the screen, including the indirect ones — `navInbox` is a real
key, but it is built from a list, so a grep anchored on `ValueKey('` would
miss it:

```console
$ grep -rnE "ValueKey\(|Semantics\(|tooltip:" lib/features/inbox/ lib/app/
lib/features/inbox/inbox_page.dart:39:  key: const ValueKey('inboxCount'),
lib/features/inbox/inbox_page.dart:48:  key: const ValueKey('archiveAllButton'),
lib/features/inbox/inbox_page.dart:65:  key: const ValueKey('inboxEmpty'),
lib/features/inbox/inbox_page.dart:77:  key: ValueKey('inboxRow_${message.id}'),
lib/features/inbox/inbox_page.dart:85:  child: Semantics(
lib/features/inbox/inbox_page.dart:136:  tooltip: 'Archive',
lib/app/app_nav.dart:87:  key: ValueKey(item.navKey),
```

`inboxRow_${message.id}` is built from runtime data, so it is not usable as
a finder. The per-row archive control is reached by its semantics label
instead.

The setup handler, and what it returns — which is what makes an `expect`
possible:

```console
$ grep -rn "\.register('app\." lib/
lib/main.dart:131:  registry.register('app.seedInbox', (params) async {
                     // returns {'status': 'ok', 'count': <int>}
```

And the fragment to reuse rather than retype:

```console
$ grep -rln '"hidden": true' assets/dev_flows/
assets/dev_flows/add_job.json
assets/dev_flows/sign_in.json
```

### What comes back

```json
{
  "$schema": "https://raw.githubusercontent.com/lovemydocs/fanny/main/schema/fanny-flow.schema.json",
  "flows": [
    {
      "id": "inbox_archive_all",
      "name": "Archive the inbox",
      "layer": "ui",
      "domain": "inbox",
      "mutates": true,
      "description": "Seeds four messages, archives each one, and asserts the empty state.",
      "steps": [
        {
          "id": "reset",
          "name": "Reset the board",
          "action": "app.resetBoard",
          "params": {}
        },
        {
          "id": "sign_in",
          "name": "Sign in",
          "action": "ui.runFlow",
          "params": { "flowId": "sign_in" }
        },
        {
          "id": "seed",
          "name": "Seed four messages",
          "action": "app.seedInbox",
          "params": { "count": 4 },
          "expect": [{ "path": "count", "min": 1 }]
        },
        {
          "id": "open_inbox",
          "name": "Open Inbox",
          "action": "ui.tap",
          "params": { "key": "navInbox" }
        },
        {
          "id": "wait_rows",
          "name": "Wait for the messages",
          "action": "ui.waitFor",
          "params": { "label": "inboxMessage", "visible": true, "timeoutSeconds": 15 }
        },
        {
          "id": "archive_each",
          "name": "Archive each message",
          "action": "ui.tap",
          "params": { "label": "archiveMessage", "index": 0 },
          "repeat": { "whileVisible": { "label": "archiveMessage" }, "max": 6 }
        },
        {
          "id": "wait_empty",
          "name": "Wait for the empty state",
          "action": "ui.waitFor",
          "params": { "key": "inboxEmpty", "visible": true, "timeoutSeconds": 15 }
        },
        {
          "id": "read_count",
          "name": "Read the count",
          "action": "ui.readText",
          "params": { "key": "inboxCount" },
          "extract": { "countText": "text" }
        }
      ]
    }
  ]
}
```

Three things worth noticing, because they are the difference between a
flow and a recording:

- It ends on `wait_empty` and `read_count` — the thing the journey was
  *for* — not on the tap that triggered it.
- `expect` on the seed step means a broken `app.seedInbox` fails there,
  with a clear reason, instead of three steps later for an unclear one.
- `mutates: true`, because the next flow in **Run All** would otherwise
  start from an inbox this one emptied.

**Reference answer:** [`inbox_triage.json`](../example/assets/dev_flows/inbox_triage.json).

### What the linter says

```console
$ dart run fanny:fanny_lint assets/dev_flows

23 catalog(s) checked: 0 error(s), 0 warning(s).
```

---

## 2. A journey that needs setup, asserting a state you cannot see

This is the case where reading the source beats looking at the screen.

### The ask

> add a flow that checks the job screen recovers when the network is down

### Why the screen cannot tell you this

The four states of the job screen are mutually exclusive, so **Copy screen
outline** can only ever show you one of them:

```console
$ grep -rnE "ValueKey\(" lib/features/jobs/job_detail_page.dart
lib/features/jobs/job_detail_page.dart:103:  key: const ValueKey('jobLoader'),
lib/features/jobs/job_detail_page.dart:125:  key: const ValueKey('jobError'),
lib/features/jobs/job_detail_page.dart:128:  key: const ValueKey('retryButton'),
lib/features/jobs/job_detail_page.dart:167:  key: const ValueKey('jobSummary'),
```

Looking at a loaded job, you would never learn that `jobError` and
`retryButton` exist. Reading the file, you get all four — and the flow can
assert the *transition* between them.

### The setup it needs

Taps alone cannot take the network down. The handler that can is already
registered:

```console
$ grep -rn "register('app.setLab" -A 9 lib/main.dart
lib/main.dart:112:  registry.register('app.setLab', (params) async {
                      // flag: brokenLayout | flakySync | offline | hostCatalog
                      // throws ArgumentError on an unknown flag
```

Had it not been, this is the point where the skill offers to write one
rather than inventing a journey of taps that cannot reach the state.

### The steps that matter

```json
{
  "id": "go_offline",
  "name": "Go offline",
  "action": "app.setLab",
  "params": { "flag": "offline", "value": true }
},
{
  "id": "open_job",
  "name": "Open the Boiler job",
  "action": "ui.tap",
  "params": { "key": "jobBoiler", "timeoutSeconds": 15 }
},
{
  "id": "wait_error",
  "name": "Wait for the error",
  "action": "ui.waitFor",
  "params": { "key": "jobError", "visible": true, "timeoutSeconds": 15 }
},
{
  "id": "back_online",
  "name": "Back online",
  "action": "app.setLab",
  "params": { "flag": "offline", "value": false }
},
{
  "id": "retry_load",
  "name": "Retry",
  "action": "ui.tap",
  "params": { "key": "retryButton" }
},
{
  "id": "wait_summary",
  "name": "Wait for the job to load",
  "action": "ui.waitFor",
  "params": { "key": "jobSummary", "visible": true, "timeoutSeconds": 15 }
}
```

A flow that sets a debug flag must put it back, whatever happens. Use
`alwaysRun` on the cleanup step so a failure halfway through does not
leave the next flow offline:

```json
{
  "id": "cleanup",
  "name": "Clear the offline flag",
  "action": "app.setLab",
  "params": { "flag": "offline", "value": false },
  "alwaysRun": true
}
```

**Reference answer:** [`offline_recovery.json`](../example/assets/dev_flows/offline_recovery.json).

---

## 3. A step misses, and the HUD says why

A clean lint is not a passing flow. The linter checks the catalog is
well-formed and self-consistent; whether a finder matches a real widget
only a run can tell you.

Say the model reached for the per-row key it saw in the source,
`ValueKey('archiveRow_${message.id}')`, and guessed at the id. The HUD's
**Copy failure** gives you this. Paste it back:

```text
Fanny flow failure. Fix this step.

Flow: Archive the inbox
id: inbox_archive_all
layer: ui · domain: inbox

Step 6/8 · failed
id: archive_each
name: Archive each message
action: ui.tap
duration: 15.0s

Error:
Timed out after 15s waiting for key=archiveRow_1 (exists=0, visible=0,
needed 1 index 0, nearMiss=none)

Params:
{
  "key": "archiveRow_1"
}

Screen (7):
key=navInbox label="Inbox" type=AppNavButton
key=inboxCount text="4 messages"
key=archiveAllButton text="Archive all" type=AppSecondaryButton
key=archiveRow_parts label="archiveMessage"
key=archiveRow_sla label="archiveMessage"
key=archiveRow_assigned label="archiveMessage"
...
```

The `Screen` block is ground truth and beats anything read out of the
source. Here it settles the question in one line: the ids are `parts`,
`sla` and `assigned`, not `1` — so no fixed key is right, because the rows
depend on data. What every row *does* share is the semantics label, so the
finder stops naming a row and names the kind of control instead:

```json
"params": { "label": "archiveMessage", "index": 0 },
"repeat": { "whileVisible": { "label": "archiveMessage" }, "max": 6 }
```

Always tap index 0 and repeat while any row is left: the list reindexes as
each one goes.

Change the one step the report names. Do not rewrite the flow — the other
seven steps were never in question.

Two readings that are *not* a finder problem, and should be called that:

- `exists=1, visible=0` — the widget is there but covered, off-screen or
  zero-size. The flow needs a `ui.scrollUntilVisible`, not a different
  finder.
- The `Screen` block shows a different screen entirely. An earlier step
  did not land, and fixing this one hides the real failure.

---

## 4. A control with no key

### The ask

> automate the contact form on the site screen

### What gets read out of the code

```console
$ grep -rnE "ValueKey\(" lib/features/site/site_page.dart
lib/features/site/site_page.dart:48:  key: const ValueKey('siteTitle'),
lib/features/site/site_page.dart:70:  key: const ValueKey('addContactButton'),
```

Suppose the form's name field had no key. The tempting move is a `text` or
`label` finder. The better one, which Fanny's README invites — *key the
screen you are automating now* — is to add the key, because a `text`
finder breaks on the next copy change or translation.

So the skill says what it is about to change, and changes only that —
following how this app already names fields, which is `AppField`'s
`fieldKey` rather than a `key:` on the wrapper, because the `ValueKey`
belongs on the inner `TextField` where `ui.enterText` can find the
editable:

```dart
AppField(
  fieldKey: 'contactNameField',   // added
  label: t('site.contactName'),
  controller: _nameController,
)
```

Then `flutter analyze`, then the step uses the new key. You get told which
widgets were touched, in the same reply as the catalog.

Matching the app's own convention is the point. A `key:` on the `AppField`
wrapper would compile, read fine in review, and still miss: `ui.enterText`
needs the editable, not the box around it.

It will not do this silently, and it will not do it at all if you would
rather it did not — say so and it falls back to `text` or `label`, with
the caveat stated.

---

## What AI does not do for you

- **It cannot run the flow.** Press **Run** yourself, in **Follow** pace
  the first time, and watch where it goes.
- **It cannot see dynamic content.** An option loaded from the network, a
  date, a name: those are invisible in the source. Tap **Copy screen
  outline** and paste it.
- **It does not know what matters.** It will happily assert that a button
  exists. Whether the flow checks the thing your users actually care about
  is still your call — read the `expect`s before you keep the file.

The loop that works: ask, read what comes back, run it, paste the failure
report, run it again.
