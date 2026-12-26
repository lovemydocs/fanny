import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import '../data/job.dart';
import '../features/demo/demo_launch_feedback.dart';
import '../features/jobs/job_detail_page.dart';
import '../features/site/site_page.dart';

/// Root navigator, shared with `UiFlowConfig` so Fanny can leave and reopen
/// the runner shell.
final appNavigatorKey = GlobalKey<NavigatorState>();

/// Opens the flow runner. Warms the catalog first when empty so the page is
/// not stuck on a bare spinner after a cold **Open Fanny** tap.
Future<void> openFlowRunner() async {
  final needsWarm = FlowCatalog.all.isEmpty;
  if (needsWarm) DemoLaunchFeedback.show();
  try {
    if (needsWarm) {
      await FlowCatalogLoader.load();
    }
  } catch (error) {
    debugPrint('Open Fanny: catalog warm failed: $error');
  } finally {
    if (needsWarm) DemoLaunchFeedback.hide();
  }
  appNavigatorKey.currentState?.push(
    MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
  );
}

void openJobDetail(Job job) {
  appNavigatorKey.currentState?.push(
    MaterialPageRoute<void>(builder: (_) => JobDetailPage(job: job)),
  );
}

void openSitePage() {
  appNavigatorKey.currentState?.push(
    MaterialPageRoute<void>(builder: (_) => const SitePage()),
  );
}

void popToRoot() {
  appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
}
