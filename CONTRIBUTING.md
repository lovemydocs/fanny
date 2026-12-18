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
  there. A new field on a flow or a step is the same story in
  `test/src/docs/schema_sync_test.dart`: the schema is published and editors
  validate against it, so a field it does not know underlines valid JSON for
  everyone using it.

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

If you change the service surface, drive it against that running app as well.
`run` and `recording start` both walk the live widget tree, which no unit test
has:

```bash
cd example && flutter run -d chrome   # any device; note the VM Service URI
dart run tool/service_smoke.dart http://127.0.0.1:PORT/TOKEN=
```

Pull requests should include a `CHANGELOG.md` entry under `## Unreleased`,
in the same voice as the existing lines. Start that heading if it is not
there; the release renames it to the version.

## Branches and releases

The default branch is `main`, and it is always publishable. Branch from it,
send a pull request back to it, and release by tagging. There is no
integration branch: CI runs the suite on every pull request, so what is on
`main` is what the next tag would publish.

- **`main`** — what ships. Annotated tags `vX.Y.Z` trigger the pub.dev
  publish workflow. Do not rewrite or move `v1.0.0`.
- **`release/1.x`** — only when a published line needs a patch after `main`
  has moved past it. Cut it from the tag then, rather than keeping one
  alive: `git checkout -b release/1.2 v1.2.0` recovers the line exactly.
- **`hotfix/**`** — urgent fixes against a published line when needed.

Cutting a release (for example 1.4.0):

1. Branch from `main`.
2. `dart run tool/release.dart 1.4.0`. It writes the version everywhere it
   is named — `pubspec.yaml`, the README install snippet and its image
   cache-bust params, the setup skill, and the version an exported report is
   signed with — renames `## Unreleased` to `## 1.4.0`, and then runs
   `flutter analyze` and `flutter test`. It refuses before writing anything
   if the changelog has no entries to release, and it never touches git.
   `dart run tool/release.dart --check` verifies the same files without
   changing them, and `test/src/docs/version_sync_test.dart` fails from CI
   if one is left behind, so there is no place to remember by hand.
3. Pull request, CI green, merge.
4. Tag `v1.4.0` on `main` and push it. **The tag is the publish**: it starts
   the workflow, which refuses to run when the tag and `pubspec.yaml`
   disagree.

Patching a published line that `main` has moved past (for example 1.2.1):

1. `git checkout -b release/1.2 v1.2.0`, commit the fix, bump, tag `v1.2.1`.
2. Cherry-pick the fix onto `main` if it still applies there.

## Code of conduct

Be decent to each other. We moderate issues and pull requests on that
basis alone.
