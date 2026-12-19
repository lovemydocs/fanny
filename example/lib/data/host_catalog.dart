import 'dart:convert';

import '../app/app_state.dart';
import 'recording_client.dart';

/// A catalog served over HTTP instead of bundled, for whoever passes one:
///
/// ```sh
/// flutter run -d chrome --dart-define=FANNY_CATALOG_URL=\
///   https://raw.githubusercontent.com/lovemydocs/fanny/main/example/remote_flows/field_desk_remote.json
/// ```
///
/// The flows then come down with the app rather than inside it, which is how
/// a QA catalog gets updated without shipping a build.
const catalogUrl = String.fromEnvironment('FANNY_CATALOG_URL');

/// Catalog the *host* owns, handed to Fanny through
/// `FannyAssets.extraCatalog`.
///
/// Fanny never fetches anything: it asks for JSON and the host decides where
/// that comes from. With [catalogUrl] set this really does fetch it; without
/// one it is built in memory after a short delay, so the runner shows the
/// loading notice with no network at all. Flows whose `id` also exists under
/// `assets/dev_flows/` replace the asset copy and get a **Host** badge, which
/// is what `smoke` demonstrates.
Future<String?> loadHostCatalog() async {
  if (!AppState.labHostCatalog.value) return null;

  if (catalogUrl.isNotEmpty) {
    final response = await exampleHttp.get(Uri.parse(catalogUrl));
    if (response.statusCode != 200) {
      // The throw is the point: Fanny keeps the asset flows and shows this
      // text as a notice, rather than starting with half a catalog.
      throw StateError('HTTP ${response.statusCode} from $catalogUrl');
    }
    return response.body;
  }

  await Future<void>.delayed(const Duration(milliseconds: 400));
  return jsonEncode(<String, dynamic>{
    'flows': [
      {
        'id': 'smoke',
        'name': 'Smoke · host',
        'layer': 'ui',
        'domain': 'general',
        'description':
            'Host copy of the asset smoke flow. Same id, so it replaces '
            'the bundled one and shows the Host badge.',
        'steps': [
          {'id': 'reset', 'name': 'Reset board', 'action': 'app.resetBoard'},
          {
            'id': 'sign_in',
            'name': 'Sign in',
            'action': 'ui.runFlow',
            'params': {'flowId': 'sign_in'},
          },
          {
            'id': 'open_dashboard',
            'name': 'Open Dashboard',
            'action': 'ui.tap',
            'params': {'key': 'navDashboard'},
          },
          {
            'id': 'read_open',
            'name': 'Read open count',
            'action': 'ui.readText',
            'params': {'key': 'metricOpen'},
            'extract': {'open': 'text'},
            'expect': [
              {'path': 'text', 'notEmpty': true},
            ],
          },
          {
            'id': 'stamp',
            'name': 'Stamp the host run',
            'action': 'app.stamp',
            'params': {'label': 'host-smoke'},
            'expect': [
              {'path': 'stamp', 'contains': 'host-smoke'},
            ],
          },
        ],
      },
      {
        'id': 'host_smoke',
        'name': 'Host only smoke',
        'layer': 'ui',
        'domain': 'general',
        'description':
            'Only exists in the host catalog: counts jobs, then opens Inbox.',
        'steps': [
          {
            'id': 'metrics',
            'name': 'Read metrics',
            'action': 'app.metrics',
            'expect': [
              {'path': 'open', 'min': 1},
            ],
          },
          {
            'id': 'open_inbox',
            'name': 'Open Inbox',
            'action': 'ui.tap',
            'params': {'key': 'navInbox'},
          },
          {
            'id': 'wait_count',
            'name': 'Wait for the inbox count',
            'action': 'ui.waitFor',
            'params': {'key': 'inboxCount', 'visible': true},
          },
        ],
      },
    ],
  });
}
