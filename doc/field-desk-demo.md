# Field desk demo

The [`example/`](../example/) app is **Field desk**, the live demo at
[lovemydocs.github.io/fanny](https://lovemydocs.github.io/fanny/). This page
covers the Follow-pace visuals and the two one-tap entry points visitors see
without opening Automations.

## Ghost finger and live HUD captions

In **Follow** pace, Fanny paints a ghost finger over the live UI and shows a
short caption for the step that is about to run. Both are controlled by
`UiFlowConfig.showGhostFinger` (default `true`).

| Pace | Ghost finger | Step captions |
| --- | --- | --- |
| **Follow** | Yes, when `showGhostFinger` is on | Yes, when `showGhostFinger` is on |
| **Fast** | Never | Never |

Fast always skips the overlay, so CI / gate runs stay overhead-free even if
the flag is left on. The live HUD can flip the flag mid-run; hosts can also
pass `showGhostFinger` to `UiFlowConfig.configure`.

## Watch Fanny work

The floating **Watch Fanny work** card (EN) / **Mira a Fanny trabajar** (ES)
appears once per process on first open. Dismiss it with the **×** in the
corner (tooltip **Not now** / **Ahora no**); it does not return for the rest
of the session.

Tapping **Watch Fanny work** starts the same **Run all** batch Automations
would run, in Follow pace, with the ghost finger and captions on. Flows that
need a session sign in themselves — no credentials hunt, no Automations menu.
A compact **Starting demo…** / **Iniciando demo…** chip appears immediately
so the first launch never looks frozen while the catalog warms and the HUD
mounts. The example also preloads the flow catalog after the first frame.

The card also carries **Break the app** as a secondary action so visitors can
open the failure lab without a second control on the login form.

## Open Fanny

On the login screen, a compact **Open Fanny** (EN) / **Abrir Fanny** (ES)
control opens the flow runner shell (`FlowRunnerPage`) without starting a
flow — the same entry as Automations in the signed-in header.

## Break the app

**Break the app** (EN) / **Rompe la app** (ES) sits in the Field desk header
and on the **Watch Fanny work** starter card so visitors do not have to dig
into Settings to find the failure lab.

It opens a compact sheet (dialog on wide screens) with three real modes:

| Option | Lab switch | Flow (Follow pace) |
| --- | --- | --- |
| Broken layout | `brokenLayout` | `audit_overflow` |
| Flaky sync | `flakySync` | `flaky_sync` |
| Offline | `offline` | `offline_recovery` |

Each option arms the matching Settings switch and launches that flow so Fanny
can catch or recover from the failure on screen. **Reset lab switches** /
**Restaurar laboratorio** clears the three fault toggles in one tap when any
are active (the host-catalog preference is left alone).

The same switches still live under Settings → Automation lab for flows that
flip them themselves.
