import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import '../data/job.dart';
import '../features/jobs/job_detail_page.dart';
import '../features/site/site_page.dart';

/// Root navigator, shared with `UiFlowConfig` so Fanny can leave and reopen
/// the runner shell.
final appNavigatorKey = GlobalKey<NavigatorState>();

void openFlowRunner() {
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
