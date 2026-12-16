/// Saves a Fanny run file, whichever platform the demo is running on.
///
/// The web build downloads it through the browser; everything else writes it
/// to a temp file. Fanny itself has no file-system dependencies — this is the
/// host's half of `UiFlowConfig.exportRunFile`.
export 'run_export_io.dart' if (dart.library.js_interop) 'run_export_web.dart';
