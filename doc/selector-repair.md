# Selector repair

When a literal `ui.tap`, `ui.readText`, or `ui.waitFor` finder times out with
no matches, Fanny may attach a deterministic `selectorRepair` suggestion to the
failed step (see [Flow reference · Evidence](reference.md#evidence)).

The live HUD failure inspector surfaces that suggestion in plain language
(for example `Use doneButton instead of doneBtn`) and offers **Apply & rerun**
(primary) plus **Apply only**. Both apply the guarded RFC 6902 patch — or a
direct finder replace when no patch is attached — to an **in-memory session
copy** of the flow. Asset JSON on disk is never modified. The patched flow is
tracked like a Paste override (`Repaired in this session`) so a later full
rerun or catalog open picks it up for the rest of the session.
