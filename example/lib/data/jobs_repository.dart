import '../app/app_state.dart';
import 'job.dart';

/// In-memory repository with simulated latency and failures.
///
/// The automation lab switches in Settings drive the failure modes, which is
/// what the `flaky_sync` and `offline_recovery` flows exercise.
class JobsRepository {
  JobsRepository({this.latency = const Duration(milliseconds: 700)});

  final Duration latency;

  int _syncAttempts = 0;

  /// Attempts since the last successful sync (shown in the failure message).
  int get syncAttempts => _syncAttempts;

  Future<JobDetail> loadDetail(Job job) async {
    await Future<void>.delayed(latency);
    if (AppState.labOffline.value) {
      throw StateError('Offline: job ${job.id} could not be loaded');
    }
    return JobDetail(
      job: job,
      summary:
          '${job.title} at ${job.subtitle}. '
          'Access through the yard gate, keys at reception.',
      checklist: const ['Isolate supply', 'Replace seal', 'Pressure test'],
      parts: const ['Seal kit 24mm', 'Gasket 3/4"', 'Thread tape'],
      history: const [
        'Visit logged · parts ordered',
        'Call with site lead',
        'Job created from inbox',
      ],
    );
  }

  /// Fails twice before it succeeds while `Flaky sync` is on.
  Future<Map<String, dynamic>> sync() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (AppState.labOffline.value) {
      throw StateError('Offline: sync unavailable');
    }
    if (AppState.labFlakySync.value) {
      _syncAttempts++;
      if (_syncAttempts < 3) {
        throw StateError('Sync failed (attempt $_syncAttempts of 3)');
      }
    }
    _syncAttempts = 0;
    return {
      'status': 'ok',
      'open': AppState.openCount,
      'done': AppState.doneCount,
      'overdue': AppState.overdueCount,
    };
  }

  void resetSyncAttempts() => _syncAttempts = 0;
}

final jobsRepository = JobsRepository();
