<!-- Linked from README.md. Installing the four bundled skills, and what each one is for. -->

# Skills: an agent in your editor

Fanny ships its skills inside the package, so installing them is one
command and no file copying. Fanny's own installer targets Claude Code:

```sh
dart run fanny:fanny_skill --install
```

That copies [`skills/`](../skills) into `.claude/skills/` — it finds itself in
the pub cache, so there are no paths for you to look up. Run it without
`--install` to list them, add `--skill fanny-flow` for one of them, or point
it elsewhere with `--dir .cursor/skills`.

Four ship with the package:

| Skill | Ask it for |
| --- | --- |
| [`fanny-flow`](../skills/fanny-flow) | A flow: write one, extend one, or fix a step from a failure report |
| [`fanny-setup`](../skills/fanny-setup) | Wiring Fanny into an app, or repairing a wiring that is already there |
| [`fanny-host-hooks`](../skills/fanny-host-hooks) | Teaching Fanny your design system when a step cannot reach a widget |
| [`fanny-migrate`](../skills/fanny-migrate) | Porting an `integration_test`, Patrol or Maestro suite into flows |

For any other agent, the Dart team's own CLI reads the same folders and
knows where each assistant keeps them:

```sh
dart run skills@ get fanny            # or: get --all, for every dependency
dart run skills@ get fanny --agent claude   # antigravity, cursor, copilot, codex, …
```

It installs into `.claude/skills/`, `.cursor/skills/` and the rest, and
`dart run skills@ prune` cleans up after a dependency you dropped. The
`skills@` form needs a Dart new enough to run a package without depending on
it; on an older SDK, `dart pub global activate skills` and then `skills get
fanny` does the same job. Fanny's own installer has no such requirement.

Then ask for a flow the way you would ask a colleague:

> add a Fanny flow that signs in and archives the inbox

The skill reads your `ValueKey`s, your `registerWidgetType` names, your
`app.*` handlers and your existing fragments out of the source, writes the
catalog, and runs the linter before handing it back. If a control has no
stable key, or the journey needs a setup handler you do not have, it
offers to add it — after telling you what it is about to change.

Worked examples, including a step that fails and gets fixed, are in
[`ai-flow-examples.md`](ai-flow-examples.md).

On its own the skill cannot see a running app, so **Copy screen outline**
and the HUD failure report are the fastest way to tell it what a screen
really contains. Add one call and it stops being blind — that is
[Let a tool drive the build](service-extensions.md), the third route.

