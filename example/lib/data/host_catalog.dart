import 'dart:convert';

import '../app/app_state.dart';

/// Catalog the *host* owns, handed to Fanny through
/// `FannyAssets.extraCatalog`.
///
/// A real app would fetch this from its own backend (Fanny never sees the
/// URL). Here it is built in memory after a short delay so the runner shows
/// the loading notice. Flows whose `id` also exists under
/// `assets/dev_flows/` replace the asset copy and get a **Host** badge, which
/// is what `smoke` demonstrates.
Future<String?> loadHostCatalog() async {
  if (!AppState.labHostCatalog.value) return null;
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
