# Contributing to Fanny

Thanks for taking the time. Fanny is small on purpose, so the bar for new
surface area is high and the bar for fixes is low — bug reports and failing
cases are always welcome.

## Reporting a bug

A flow that fails is the best bug report. In the HUD, open the failed step
and use **Copy failure report**: it carries the step, the finder, the
candidates Fanny saw, the screen outline and the step trace. Paste that
into an [issue](https://github.com/lovemydocs/fanny/issues) with the
Flutter version (`flutter --version`) and the platform you ran on.

If the problem is in your own app rather than in a flow, a widget snippet
that reproduces it is enough — the driver is plain Flutter, so most issues
reproduce in a `testWidgets` case.

## Proposing a change

Open an issue before a large pull request so we can agree on the shape.
Things that help a change land:

- **Keep the dependency list at one.** The Flutter SDK is the only
  dependency and there is no code generation; a change that adds either is
  unlikely to be merged.
- **Do not break existing catalogs.** New actions, parameters and finders
  are additive; anything that changes the meaning of an existing flow waits
  for a major release. See *Versioning and support* in the README.
- **Teach, do not hardcode.** Host apps describe their own widgets through
  the `UiDriver` hooks. Material-specific behaviour belongs behind a hook,
  not in the driver.
- **Document the step.** A new action or parameter needs a line in the
  `doc/reference.md` table and an entry in `schema/fanny-flow.schema.json`,
  so editors keep autocompleting. A new lint rule needs its id in
  `FlowCatalogLint.rules` and a row in the *Lint rules* table of the same
  page — `test/src/docs/lint_rules_sync_test.dart` fails until both are
  there.

## Working on the code

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
cd example && flutter analyze && flutter test
```

The example app in [`example/`](example/) is the integration test we run by
hand: if you change the driver, run the catalog from the HUD (**Run
automations** → **Run All**) and check the flows still pass.

Pull requests should include a `CHANGELOG.md` entry under the unreleased
heading, in the same voice as the existing lines.

## Branches and releases

We use a light Git Flow. The default branch is `develop`.

- **`develop`** — integration for the next minor. Open feature branches
  from here and send pull requests back to `develop`.
- **`main`** — what is published. It only moves when a release or a
  patch lands. Annotated tags `vX.Y.Z` on `main` trigger the pub.dev
  publish workflow. Do not rewrite or move `v1.0.0`.
- **`release/1.0`** — the 1.0 line, at the same commit as `v1.0.0`.
  Patch releases (`1.0.x`) start here.
- **`hotfix/**`** — urgent fixes against a published line when needed.

Cutting the next minor (for example 1.1):

1. Branch `release/1.1` from `develop`.
2. Move `## Unreleased` into `## 1.1.0` in `CHANGELOG.md`, bump
   `pubspec.yaml`, and refresh README cache-bust query params.
3. Merge into `main`, tag `v1.1.0`, then merge `main` back into
   `develop`.

Patching 1.0.x:

1. Commit on `release/1.0`.
2. Merge into `main`, tag `v1.0.x`, then merge into `develop`.

## Code of conduct

Be decent to each other. We moderate issues and pull requests on that
basis alone.
