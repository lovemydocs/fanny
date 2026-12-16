import 'package:fanny/src/engine/fanny_actions.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/ui/human_prompt.dart';

/// The generic `ui.*` handlers, keyed by action name.
///
/// Keys are asserted to equal [fannyUiActions] so the table the linter and
/// the AI prompt read cannot drift from what actually gets registered.
Map<String, AsyncHandler> get fannyUiHandlers => const {
  'ui.tap': UiDriver.tap,
  'ui.drag': UiDriver.drag,
  'ui.longPress': UiDriver.longPress,
  'ui.doubleTap': UiDriver.doubleTap,
  'ui.swipe': UiDriver.swipe,
  'ui.hideKeyboard': UiDriver.hideKeyboard,
  'ui.scrollUntilVisible': UiDriver.scrollUntilVisible,
  'ui.selectOption': UiDriver.selectOption,
  'ui.confirmDialog': UiDriver.confirmDialog,
  'ui.confirm': HumanPrompt.confirm,
  'ui.ask': HumanPrompt.ask,
  'ui.waitFor': UiDriver.waitFor,
  'ui.waitUntilGone': UiDriver.waitUntilGone,
  'ui.assertAbove': UiDriver.assertAbove,
  'ui.readText': UiDriver.readText,
  'ui.enterText': UiDriver.enterText,
  'ui.back': UiDriver.back,
  'ui.auditScreen': UiDriver.auditScreen,
};

/// Registers the generic `ui.*` actions. Host apps can overwrite any name.
void registerFannyUiHandlers(FlowHandlerRegistry registry) {
  final handlers = fannyUiHandlers;
  assert(
    handlers.keys.toSet().difference(fannyUiActions).isEmpty &&
        fannyUiActions.difference(handlers.keys.toSet()).isEmpty,
    'fannyUiHandlers and fannyUiActions have drifted: '
    'only in handlers ${handlers.keys.toSet().difference(fannyUiActions)}, '
    'only in actions ${fannyUiActions.difference(handlers.keys.toSet())}',
  );
  handlers.forEach(registry.register);
}
