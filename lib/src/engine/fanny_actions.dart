// Canonical Fanny action names and their static param contracts.
//
// Flutter-free on purpose: `bin/fanny_lint.dart` and `FlowCatalogLint`
// import this file, so the linter runs under the plain Dart VM
// (`dart run fanny:fanny_lint`) without booting a Flutter app.
//
// Every entry below mirrors a check the runtime already performs. Keep the
// comment next to each one pointing at the code that enforces it, so a
// future change to the driver is easy to reflect here.

/// Inlined by `FlowStepExpander` instead of dispatched to a handler, so it
/// is never in [fannyUiActions] and never counts as an unknown action.
const fannyRunFlowAction = 'ui.runFlow';

/// Every `ui.*` action `registerFannyUiHandlers` registers.
///
/// Asserted against the handler table in `fanny_ui_handlers.dart`, so the
/// two cannot drift.
const fannyUiActions = <String>{
  'ui.tap',
  'ui.doubleTap',
  'ui.longPress',
  'ui.enterText',
  'ui.waitFor',
  'ui.waitUntilGone',
  'ui.readText',
  'ui.selectOption',
  'ui.confirmDialog',
  'ui.confirm',
  'ui.ask',
  'ui.scrollUntilVisible',
  'ui.drag',
  'ui.swipe',
  'ui.auditScreen',
  'ui.assertAbove',
  'ui.hideKeyboard',
  'ui.back',
};

/// Params the handler rejects outright when missing, each with the
/// `ArgumentError` that proves it.
///
/// `ui.enterText` text (ui_driver.dart:900), `ui.drag` fromKey/toKey
/// (:972, :975), `ui.confirmDialog` dialogType/primaryType (:649, :652),
/// `ui.assertAbove` key/thanKey (:795, :798), `ui.confirm` / `ui.ask`
/// message (human_prompt.dart:36, :67), `ui.runFlow` flowId
/// (flow_step_expander.dart:47).
const fannyRequiredParams = <String, Set<String>>{
  'ui.enterText': {'text'},
  'ui.drag': {'fromKey', 'toKey'},
  'ui.confirmDialog': {'dialogType', 'primaryType'},
  'ui.assertAbove': {'key', 'thanKey'},
  'ui.confirm': {'message'},
  'ui.ask': {'message'},
  fannyRunFlowAction: {'flowId'},
};

/// Required params that accept an empty string.
///
/// `ui.enterText` only rejects a null text (ui_driver.dart:899): `""`
/// clears the field, which is a real step — see
/// `example/assets/dev_flows/cucumber_failure_demo.json`. Every other
/// required param is rejected when empty as well.
const fannyEmptyAllowedParams = <String, Set<String>>{
  'ui.enterText': {'text'},
};

/// Param pairs the handler requires to differ: `ui.drag` fromKey/toKey
/// (ui_driver.dart:978) and `ui.assertAbove` key/thanKey (:801).
const fannyDistinctParams = <String, List<List<String>>>{
  'ui.drag': [
    ['fromKey', 'toKey'],
  ],
  'ui.assertAbove': [
    ['key', 'thanKey'],
  ],
};

/// Params that name a widget. A `ui.*` step needs at least one, unless its
/// action is in [fannyFinderlessActions].
const fannyFinderParams = <String>{
  'key',
  'text',
  'label',
  'type',
  'icon',
  'l10n',
};

/// Actions that drive the screen as a whole, the person watching, or a
/// target named by params other than a finder.
const fannyFinderlessActions = <String>{
  'ui.back',
  'ui.hideKeyboard',
  'ui.auditScreen',
  'ui.confirm',
  'ui.ask',
  // Named by fromKey / toKey.
  'ui.drag',
  // Named by dialogType / primaryType.
  'ui.confirmDialog',
  // Finder optional: without one it swipes from the screen centre.
  'ui.swipe',
  fannyRunFlowAction,
};

/// Accepted `direction` values. Anything else silently becomes `down`
/// (ui_driver.dart:2839), so a typo here is invisible at run time.
const fannySwipeDirections = <String>{'up', 'down', 'left', 'right'};

/// Params restricted to a fixed set of values.
///
/// `placement` throws on anything else (ui_driver.dart:3258); `direction`
/// and `button` fall back silently, to `down` (:2845) and to the primary
/// button (:642), which is the worse failure of the two because nothing
/// reports it.
const fannyEnumParams = <String, Set<String>>{
  'direction': fannySwipeDirections,
  'placement': {'before', 'center', 'after'},
  'button': {'primary', 'secondary'},
};

/// What a value outside [fannyEnumParams] actually does, so a report can
/// say why it matters.
const fannyEnumParamFallbacks = <String, String>{
  'direction': 'so it silently becomes "down"',
  'button': 'so it silently taps the primary button',
  'placement': 'so ui.drag throws at run time',
};

/// Maximum `ui.runFlow` nesting, shared with `FlowStepExpander.maxDepth`.
const fannyMaxRunFlowDepth = 5;
