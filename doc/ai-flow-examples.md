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

One command, not a handful of greps: finders, registered types, app
handlers and reusable fragments in a single report.

```console
$ dart run fanny:fanny_context --feature lib/features/inbox

# Fanny context — 55 file(s): 3 usable key(s), 0 indirect, 1 run-time, 8 type(s), 12 handler(s), 2 fragment(s)
# Paste below the Journey in the Fanny prompt. A key built from run-time data is listed but commented out: it is not a finder.

Labels and ValueKeys:
  archiveAllButton   (lib/features/inbox/inbox_page.dart:48)
  inboxCount   (lib/features/inbox/inbox_page.dart:39)
  inboxEmpty   (lib/features/inbox/inbox_page.dart:65)
  # Built from run-time data: NOT usable as a finder. Name the container or a stable sibling.
  #   inboxRow_${message.id}   (lib/features/inbox/inbox_page.dart:77)

Registered types:
AppButton, AppCard, AppChip, AppDialog, AppField, AppNavButton, AppPrimaryButton, AppSecondaryButton

App handlers (id and what they return):
  app.flakySync -> {action, plus keys it spreads in}
  app.goTo -> {status, tab, index}
  app.http -> (return value not readable from the source)
  app.loadCatalog -> (return value not readable from the source)
  app.metrics -> {status, open, done, overdue, starred, inbox}
  app.resetBoard -> {status, count}
  app.seedInbox -> {status, count}
  app.setLab -> {status, flag, value}
  app.setLocale -> {status, locale}
  app.setTheme -> {status, dark, preset}
  app.stamp -> {stamp, label}
  app.suggest -> {title}

Fragments to call with ui.runFlow:
  add_job — Add job ($params: fromKey)
  sign_in — Sign in (no $params)

UiTextResolver.lookup is wired: prefer {"l10n": "key"} over a visible string, so the flow runs in every locale.
```

Three usable finders and one that only looks like one:
`inboxRow_${message.id}` is built from run-time data, so the per-row archive
control is reached by its semantics label instead.
`app.seedInbox -> {status, count}` is what makes an `expect` on the seed
step possible, and `sign_in` is a fragment to call rather than retype.

The journey still has to reach the inbox, and the nav lives outside the
feature, so scan that directory too:

```console
$ dart run fanny:fanny_context --feature lib/app

# Fanny context — 55 file(s): 6 usable key(s), 1 indirect, 1 run-time, 8 type(s), 12 handler(s), 2 fragment(s)
# Paste below the Journey in the Fanny prompt. A key built from run-time data is listed but commented out: it is not a finder.

Labels and ValueKeys:
  flowsButton   (lib/app/app_shell.dart:107)
  navBoard   (lib/app/app_nav.dart:28, via navKey:)
  navDashboard   (lib/app/app_nav.dart:24, via navKey:)
  navInbox   (lib/app/app_nav.dart:34, via navKey:)
  navSchedule   (lib/app/app_nav.dart:30, via navKey:)
  navSettings   (lib/app/app_nav.dart:36, via navKey:)
  # Built from a variable: a real finder, but trace it to its literal first.
  #   item.navKey   (lib/app/app_nav.dart:87) — literals resolved above
  # Built from run-time data: NOT usable as a finder. Name the container or a stable sibling.
  #   shell-$locale   (lib/app/app.dart:42)
```

*(Types, handlers and fragments follow, the same as above.)*

This is the case a grep anchored on `ValueKey('` never reaches. The nav is
built from a list — `ValueKey(item.navKey)` at `app_nav.dart:87` — and each
item's name is a `navKey:` argument somewhere else in the file. The scan
follows the parameter and lists all five literals, each saying `via navKey:`
so you can check the route it took; the indirect entry stays as the pointer
it is. `navInbox` is the one `open_inbox` taps.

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

22 catalog(s) checked: 0 error(s), 0 warning(s).
```

---

## 2. A journey that needs setup, asserting a state you cannot see

This is the case where reading the source beats looking at the screen.

### The ask

> add a flow that checks the job screen recovers when the network is down

### Why the screen cannot tell you this

The four states of the job screen are mutually exclusive, so **Copy screen
outline** can only ever show you one of them. The source shows all four at
once:

```console
$ dart run fanny:fanny_context --feature lib/features/jobs

# Fanny context — 55 file(s): 12 usable key(s), 1 indirect, 1 run-time, 8 type(s), 12 handler(s), 2 fragment(s)
# Paste below the Journey in the Fanny prompt. A key built from run-time data is listed but commented out: it is not a finder.

Labels and ValueKeys:
  checklistProgress   (lib/features/jobs/job_detail_page.dart:225)
  completeButton   (lib/features/jobs/job_detail_page.dart:276)
  jobError   (lib/features/jobs/job_detail_page.dart:125)
  jobLoader   (lib/features/jobs/job_detail_page.dart:103)
  jobStatus   (lib/features/jobs/job_detail_page.dart:291)
  jobSummary   (lib/features/jobs/job_detail_page.dart:167)
  jobTitle   (lib/features/jobs/job_detail_page.dart:79)
  nextStepButton   (lib/features/jobs/job_detail_page.dart:266)
  orderStatus   (lib/features/jobs/job_detail_page.dart:332)
  photoStrip   (lib/features/jobs/job_detail_page.dart:184)
  retryButton   (lib/features/jobs/job_detail_page.dart:128)
  starButton   (lib/features/jobs/job_detail_page.dart:82)
  # Built from a variable: a real finder, but trace it to its literal first.
  #   keys[i]   (lib/features/jobs/job_detail_page.dart:204)
  # Built from run-time data: NOT usable as a finder. Name the container or a stable sibling.
  #   checkItem_$i   (lib/features/jobs/job_detail_page.dart:250)
```

*(Types, handlers and fragments follow, the same as in journey 1:
`--feature` narrows the finders only.)*

`jobLoader`, `jobError`, `retryButton` and `jobSummary` are the four states.
Looking at a loaded job, you would never learn that the middle two exist —
and the flow can assert the *transition* between them.

### The setup it needs

Taps alone cannot take the network down. The handler that can is already
registered, and `fanny_context` names it — `app.setLab -> {status, flag,
value}`. What it cannot tell you is which flags that handler accepts, which
is the one thing the step has to get right, so read those from the handler
itself:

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
**Copy failure** gives you this — and `ext.fanny.report format=failure`
hands the same text to a tool, with nobody pasting anything:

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
$ dart run fanny:fanny_context --feature lib/features/site

# Fanny context — 55 file(s): 3 usable key(s), 0 indirect, 3 run-time, 8 type(s), 12 handler(s), 2 fragment(s)
# Paste below the Journey in the Fanny prompt. A key built from run-time data is listed but commented out: it is not a finder.

Labels and ValueKeys:
  addContactButton   (lib/features/site/site_page.dart:70)
  contactNameField   (lib/features/site/site_page.dart:62, via fieldKey:)
  siteTitle   (lib/features/site/site_page.dart:48)
  # Built from run-time data: NOT usable as a finder. Name the container or a stable sibling.
  #   contactName_$slug   (lib/features/site/site_page.dart:154)
  #   contactRow_$slug   (lib/features/site/site_page.dart:130)
  #   leadBadge_$slug   (lib/features/site/site_page.dart:165)

Registered types:
AppButton, AppCard, AppChip, AppDialog, AppField, AppNavButton, AppPrimaryButton, AppSecondaryButton
```

*(Types, handlers and fragments follow, the same as in journey 1:
`--feature` narrows the finders only.)*

`contactNameField` is the line worth stopping on. Nothing in `site_page.dart`
writes a `ValueKey` at all: the form says
[`AppField(fieldKey: 'contactNameField')`](../example/lib/features/site/site_page.dart#L62)
and the key is built inside the widget, at
[`app_field.dart:32`](../example/lib/design/app_field.dart#L32).
The `via fieldKey:` is the scan saying which route it took, so the claim can
be checked — and it only reads a parameter that way when the app itself
builds a key from it somewhere, which is what keeps an `apiKey:` out of a
block destined for a chat window.

Suppose the field carried no key at all. The tempting move is then a `text` or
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

In a chat window, where all it has is the source you paste:

- **It cannot run the flow.** Press **Run** yourself, in **Follow** pace
  the first time, and watch where it goes.
- **It cannot see dynamic content.** An option loaded from the network, a
  date, a name: those are invisible in the source. Tap **Copy screen
  outline** and paste it.

With the service extensions registered and a tool that can reach them, the
first two stop being true: it reads the live screen with `ext.fanny.outline`,
runs the catalog with `ext.fanny.run`, and reads the failure with
`ext.fanny.report`. See [Let a tool drive the
build](service-extensions.md). What does not change
either way:

- **It does not know what matters.** It will happily assert that a button
  exists. Whether the flow checks the thing your users actually care about
  is still your call — read the `expect`s before you keep the file.
- **It does not get to decide what changes state.** A flow marked `mutates`
  is refused until you say yes, and a run that goes green proves the finders
  matched on *that* screen in *that* state — nothing more.

The loop that works: ask, read what comes back, run it, read the failure
report, run it again — whether that report arrives by paste or over
`ext.fanny.report`.
