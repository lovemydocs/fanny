/// In-app JSON flow runner for Flutter.
///
/// Fanny drives the live widget tree from a HUD: taps, waits, gestures, and
/// reusable steps without a separate driver process. Host apps register
/// design-system hooks on [UiDriver] and open [FlowRunnerPage].
library fanny;

export 'src/cubit/flow_runner_cubit.dart';
export 'src/cubit/flow_runner_state.dart';
export 'src/engine/fanny_actions.dart';
export 'src/engine/fanny_assets.dart';
export 'src/engine/fanny_service.dart';
export 'src/engine/fanny_ui_handlers.dart';
export 'src/engine/flow_catalog.dart';
export 'src/engine/flow_catalog_lint.dart';
export 'src/engine/flow_catalog_loader.dart';
export 'src/engine/flow_catalog_paste.dart';
export 'src/engine/finder_inspector.dart';
export 'src/engine/flow_recorder.dart';
export 'src/engine/flow_execution_context.dart';
export 'src/engine/flow_handler_registry.dart';
export 'src/engine/flow_parameter_interpolator.dart';
export 'src/engine/flow_precondition_evaluator.dart';
export 'src/engine/flow_step_expander.dart';
export 'src/engine/flow_token_resolver.dart';
export 'src/engine/flow_traffic.dart';
export 'src/engine/flow_session_overrides.dart';
export 'src/engine/json_patch.dart';
export 'src/engine/selector_repair.dart' show SelectorRepair;
export 'src/engine/selector_repair_apply.dart';
export 'src/engine/ui_driver.dart';
export 'src/engine/ui_flow_config.dart';
export 'src/engine/ui_text_resolver.dart';
export 'src/models/flow_definition.dart';
export 'src/models/step_outcome.dart';
export 'src/models/step_result.dart';
export 'src/ui/fanny_palette.dart';
export 'src/ui/flow_batch_report.dart';
export 'src/ui/flow_cucumber_report.dart';
export 'src/ui/flow_execution_panel.dart';
export 'src/ui/flow_failure_report.dart';
export 'src/ui/flow_junit_report.dart';
export 'src/ui/flow_list_panel.dart';
export 'src/ui/flow_record_archive.dart';
export 'src/ui/flow_run_archive.dart';
export 'src/ui/flow_run_report.dart';
export 'src/ui/flow_runner_page.dart';
export 'src/ui/flow_step_canvas.dart';
export 'src/ui/flow_step_detail_panel.dart';
export 'src/ui/flow_step_list.dart';
export 'src/ui/human_prompt.dart';
export 'src/ui/selector_repair_section.dart';
export 'src/ui/selector_repair_session.dart';
export 'src/ui/step_presentation.dart';
export 'src/ui/step_tile.dart';
export 'src/ui/ui_batch_issue.dart';
export 'src/ui/ui_flow_finder_inspector.dart';
export 'src/ui/ui_flow_ghost_overlay.dart';
export 'src/ui/ui_flow_handoff.dart';
export 'src/ui/ui_flow_hud.dart';
export 'src/ui/ui_flow_launcher.dart';
