import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/ui/human_prompt.dart';

/// Registers the generic `ui.*` actions. Host apps can overwrite any name.
void registerFannyUiHandlers(FlowHandlerRegistry registry) {
  registry.register('ui.tap', UiDriver.tap);
  registry.register('ui.drag', UiDriver.drag);
  registry.register('ui.longPress', UiDriver.longPress);
  registry.register('ui.doubleTap', UiDriver.doubleTap);
  registry.register('ui.swipe', UiDriver.swipe);
  registry.register('ui.hideKeyboard', UiDriver.hideKeyboard);
  registry.register('ui.scrollUntilVisible', UiDriver.scrollUntilVisible);
  registry.register('ui.selectOption', UiDriver.selectOption);
  registry.register('ui.confirmDialog', UiDriver.confirmDialog);
  registry.register('ui.confirm', HumanPrompt.confirm);
  registry.register('ui.ask', HumanPrompt.ask);
  registry.register('ui.waitFor', UiDriver.waitFor);
  registry.register('ui.waitUntilGone', UiDriver.waitUntilGone);
  registry.register('ui.assertAbove', UiDriver.assertAbove);
  registry.register('ui.readText', UiDriver.readText);
  registry.register('ui.enterText', UiDriver.enterText);
  registry.register('ui.back', UiDriver.back);
  registry.register('ui.auditScreen', UiDriver.auditScreen);
}
