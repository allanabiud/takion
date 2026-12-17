import "dart:async";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/metron_request_scheduler.dart";
import "package:takion/src/core/performance/performance_metrics.dart";
import "package:takion/src/core/sync/adapters/remote_sync_adapter.dart";
import "package:takion/src/core/sync/metron_sync_state.dart";
import "package:takion/src/core/sync/outbox/outbox_executor.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/data/common/drift/daos/outbox_dao.dart";
import "package:takion/src/data/common/drift/daos/sync_cursor_dao.dart";
import "package:takion/src/data/common/drift/daos/sync_job_dao.dart";
import "package:takion/src/data/common/drift/daos/sync_lease_dao.dart";
import "package:uuid/uuid.dart";

/// What a sync run does after sending queued changes.
enum SyncPull {
  /// Fetch nothing, except what the sent changes affect.
  none,

  /// Fetch changes, skipping lists that were fetched recently.
  ifStale,

  /// Fetch everything that may have changed.
  always,
}

enum SyncEngineStatus { success, alreadyRunning, yieldedRateLimit, failed }

class SyncEngineRunResult {
  const SyncEngineRunResult({
    required this.status,
    this.outboxResult,
    this.adapterResults = const {},
    this.errorMessage,
  });

  const SyncEngineRunResult.alreadyRunning()
    : status = SyncEngineStatus.alreadyRunning,
      outboxResult = null,
      adapterResults = const {},
      errorMessage = null;

  final SyncEngineStatus status;
  final OutboxDrainResult? outboxResult;
  final Map<String, SyncAdapterResult> adapterResults;
  final String? errorMessage;

  bool get isSuccess => status == SyncEngineStatus.success;
  bool get wasAlreadyRunning => status == SyncEngineStatus.alreadyRunning;
}

class SyncEngine {
  SyncEngine({
    required SyncLeaseDao leaseDao,
    required SyncJobDao jobDao,
    required OutboxDao outboxDao,
    required OutboxExecutor outboxExecutor,
    required List<RemoteSyncAdapter> adapters,
    MetronRequestScheduler? scheduler,
    SyncCursorDao? cursorDao,
    String? runnerId,
  }) : _leaseDao = leaseDao,
       _jobDao = jobDao,
       _outboxDao = outboxDao,
       _outboxExecutor = outboxExecutor,
       _adapters = {for (final a in adapters) a.resource: a},
       _scheduler = scheduler,
       _cursorDao = cursorDao,
       _runnerId = runnerId ?? "runner-${const Uuid().v4().substring(0, 8)}" {
    _initQueueWatch();
  }

  final SyncLeaseDao _leaseDao;
  final SyncJobDao _jobDao;
  final OutboxDao _outboxDao;
  final OutboxExecutor _outboxExecutor;
  final Map<String, RemoteSyncAdapter> _adapters;
  final MetronRequestScheduler? _scheduler;
  final SyncCursorDao? _cursorDao;
  final String _runnerId;

  /// Fallback retry delay used when a rate-limit yield happens without a
  /// known reset time.
  static const _rateLimitFallbackDelay = Duration(seconds: 60);

  final StreamController<MetronSyncState> _stateController =
      StreamController<MetronSyncState>.broadcast();
  MetronSyncState _currentState = const MetronSyncState();

  /// Collection changes are not listed: asking only for what changed since
  /// last time costs a single request.
  static const _snapshotResources = {"pull_series", "wishlist", "pull_issues"};

  /// Metron cannot say what changed in these lists, so each check reads them
  /// whole. Changes made on the device are sent at once and need no check, so
  /// an automatic sync only looks again after a few hours. A sync the user
  /// starts always does.
  static const _snapshotMaxAge = Duration(hours: 3);

  StreamSubscription<int>? _outboxSub;
  Timer? _debounceTimer;
  DateTime? _scheduledFor;
  SyncPull _scheduledPull = SyncPull.none;
  bool _isDisposed = false;

  ({
    Future<SyncEngineRunResult> future,
    SyncPull pull,
    String? resource,
    bool full,
  })?
  _activeRun;

  MetronSyncState get currentState => _currentState;
  Stream<MetronSyncState> get stateStream => _stateController.stream;

  void _emit(MetronSyncState state) {
    _currentState = state;
    if (!_stateController.isClosed) {
      _stateController.add(state);
    }
  }

  void _initQueueWatch() {
    _outboxSub = _outboxDao.watchPendingCount().listen((count) {
      _emit(_currentState.copyWith(pendingQueueCount: count));
      if (count > 0 && !_currentState.isSyncing) {
        unawaited(
          _scheduleQueued("local-user", delay: const Duration(seconds: 3)),
        );
      }
    });
  }

  /// Schedules a run for when the next queued change may be sent.
  Future<void> _scheduleQueued(
    String accountId, {
    required Duration delay,
  }) async {
    final sendAt = await _outboxDao.nextSendTime(accountId);
    if (sendAt == null || _isDisposed || _activeRun != null) return;

    // Stored times are in whole seconds, so allow for the rounding.
    final wait = sendAt.difference(DateTime.now()) + const Duration(seconds: 1);
    if (wait <= delay) {
      scheduleSync(debounce: delay);
    } else if (!(_debounceTimer?.isActive ?? false) ||
        (_scheduledFor?.isAfter(DateTime.now().add(wait)) ?? true)) {
      // A run that is due sooner checks again when it ends.
      scheduleSync(debounce: wait);
    }
  }

  /// Debounces a request to sync.
  void scheduleSync({
    Duration debounce = const Duration(seconds: 3),
    String reason = "outbox_pending",
    SyncPull pull = SyncPull.none,
  }) {
    if (_isDisposed) return;
    // Replacing a scheduled run must not lose the pull it was going to do.
    if (pull.index > _scheduledPull.index) _scheduledPull = pull;
    _debounceTimer?.cancel();
    _scheduledFor = DateTime.now().add(debounce);
    _debounceTimer = Timer(debounce, () {
      final scheduledPull = _scheduledPull;
      _scheduledPull = SyncPull.none;
      AppLogger.info("Executing debounced sync job: $reason");
      requestSync(reason: reason, pull: scheduledPull);
    });
  }

  /// Requests a sync run, enqueueing a durable job and triggering execution.
  ///
  /// With [sendHeld], changes that are held back for a moment are sent too.
  Future<SyncEngineRunResult> requestSync({
    required String reason,
    bool sendHeld = false,
    String? resource,
    bool forceFullSync = false,
    SyncPull pull = SyncPull.always,
    int priority = 0,
    String accountId = "local-user",
  }) async {
    if (sendHeld) await _outboxDao.releaseWaitingEntries();
    final jobId = await _jobDao.enqueueOrMerge(
      accountId: accountId,
      reason: reason,
      resource: resource,
      priority: priority,
    );

    return runDueWork(
      trigger: reason,
      resource: resource,
      forceFullSync: forceFullSync,
      pull: pull,
      accountId: accountId,
      jobId: jobId,
    );
  }

  /// Runs due work if the database lease can be acquired.
  /// Guarantees that only one isolate (foreground or Workmanager) runs at a time.
  ///
  /// Runs within this engine never overlap either: a request that the current
  /// run already covers shares its result, and any other waits its turn.
  Future<SyncEngineRunResult> runDueWork({
    required String trigger,
    String? resource,
    bool forceFullSync = false,
    SyncPull pull = SyncPull.always,
    String accountId = "local-user",
    String? jobId,
  }) async {
    while (_activeRun != null) {
      final active = _activeRun!;
      final isCovered =
          pull != SyncPull.none &&
          active.pull.index >= pull.index &&
          (active.resource == null || active.resource == resource) &&
          (active.full || !forceFullSync);
      final result = await active.future;
      if (isCovered) {
        if (jobId != null) await _jobDao.completeJob(jobId);
        return result;
      }
    }

    final future = _run(
      resource: resource,
      forceFullSync: forceFullSync,
      pull: pull,
      accountId: accountId,
      jobId: jobId,
    );
    var leaseWasTaken = false;
    _activeRun = (
      future: future,
      pull: pull,
      resource: resource,
      full: forceFullSync,
    );
    try {
      final result = await future;
      leaseWasTaken = result.wasAlreadyRunning;
      return result;
    } finally {
      _activeRun = null;
      await _sendUnsentChanges(
        accountId,
        // The other isolate may need a while to finish.
        delay: Duration(seconds: leaseWasTaken ? 30 : 3),
      );
    }
  }

  /// Edits made while syncing do not start a run of their own.
  Future<void> _sendUnsentChanges(
    String accountId, {
    required Duration delay,
  }) async {
    if (_isDisposed || _scheduler?.rateLimitedUntil != null) return;
    await _scheduleQueued(accountId, delay: delay);
  }

  /// Whether [adapter] can be skipped because its list was just fetched.
  Future<bool> _isFresh(RemoteSyncAdapter adapter, String accountId) async {
    if (!_snapshotResources.contains(adapter.resource)) return false;
    final cursor = await _cursorDao?.get(accountId, adapter.resource);
    if (cursor == null || !cursor.isComplete) return false;
    final age = DateTime.now().difference(cursor.updatedAt);
    return !age.isNegative && age < _snapshotMaxAge;
  }

  Future<SyncEngineRunResult> _run({
    required String? resource,
    required bool forceFullSync,
    required SyncPull pull,
    required String accountId,
    required String? jobId,
  }) async {
    // Never fire into a known rate-limit blackout: yield and reschedule the
    // durable job at the reset time instead of burning quota on requests that
    // would 429 anyway.
    final blockedUntil = _scheduler?.rateLimitedUntil;
    if (blockedUntil != null && blockedUntil.isAfter(DateTime.now().toUtc())) {
      AppLogger.info(
        "SyncEngine: Rate-limited until $blockedUntil — yielding run "
        "(job: ${jobId ?? "none"}).",
      );
      return _yieldRateLimit(jobId: jobId, retryAt: blockedUntil, pull: pull);
    }

    final leaseName = "metron:$accountId";
    const leaseTtl = Duration(minutes: 9);

    final acquired = await _leaseDao.tryAcquire(
      name: leaseName,
      ownerId: _runnerId,
      ttl: leaseTtl,
    );

    if (!acquired) {
      AppLogger.info(
        "SyncEngine: Lease '$leaseName' already held by another runner. Skipping run.",
      );
      return const SyncEngineRunResult.alreadyRunning();
    }

    Timer? heartbeatTimer;
    heartbeatTimer = Timer.periodic(const Duration(minutes: 2), (_) async {
      final renewed = await _leaseDao.heartbeat(
        name: leaseName,
        ownerId: _runnerId,
        ttl: leaseTtl,
      );
      if (!renewed) {
        AppLogger.warning("SyncEngine: Failed to renew lease heartbeat");
      }
    });

    _emit(
      _currentState.copyWith(
        status: SyncStatus.syncing,
        currentPhase: "Draining outbox writes",
        errorMessage: null,
      ),
    );

    OutboxDrainResult? drainResult;
    final adapterResults = <String, SyncAdapterResult>{};
    String? criticalError;

    try {
      drainResult = await _outboxExecutor.drain(
        accountId: accountId,
        budget: const Duration(minutes: 3),
      );

      if (drainResult.stoppedDueToRateLimit) {
        AppLogger.warning(
          "SyncEngine: Outbox drain stopped due to rate limit quota.",
        );
        return _yieldRateLimit(
          jobId: jobId,
          outboxResult: drainResult,
          pull: pull,
        );
      }

      final budget = SyncBudget(
        maxRequests: 50,
        timeBudget: const Duration(minutes: 5),
      );

      final targetAdapters = resource != null
          ? [_adapters[resource]].whereType<RemoteSyncAdapter>().toList()
          : _adapters.values.toList();

      var stoppedEarly = false;
      for (final adapter in targetAdapters) {
        // New subscriptions bring new issues to the pull list, which only
        // Metron can work out.
        final isAffected =
            adapter.resource == "pull_issues" &&
            drainResult!.completedEntityTypes.contains(
              OutboxEntityType.subscription,
            );
        if (!isAffected &&
            (pull == SyncPull.none ||
                (pull == SyncPull.ifStale &&
                    await _isFresh(adapter, accountId)))) {
          continue;
        }

        if (!budget.canMakeAnotherRequest) {
          AppLogger.info(
            "SyncEngine: Budget reached during adapter run (${adapter.resource})",
          );
          stoppedEarly = true;
          break;
        }

        _emit(
          _currentState.copyWith(currentPhase: "Syncing ${adapter.resource}"),
        );

        final result = await adapter.sync(
          accountId: accountId,
          budget: budget,
          forceFullSync: forceFullSync,
          onProgress: (count) {
            if (adapter.resource == "collection") {
              _emit(_currentState.copyWith(collectionItemsSynced: count));
            } else if (adapter.resource == "pull_series") {
              _emit(_currentState.copyWith(pullListSeriesSynced: count));
            } else if (adapter.resource == "pull_issues") {
              _emit(_currentState.copyWith(pullListIssuesSynced: count));
            } else if (adapter.resource == "wishlist") {
              _emit(_currentState.copyWith(wishlistItemsSynced: count));
            }
          },
        );
        adapterResults[adapter.resource] = result;

        // Large lists take minutes, so changes made meanwhile are sent after
        // each. Never during one, or it takes what was just added for deleted.
        // After a failed attempt they wait for the next run.
        if (drainResult!.retryCount == 0) {
          drainResult = drainResult.merge(
            await _outboxExecutor.drain(
              accountId: accountId,
              budget: const Duration(minutes: 1),
            ),
          );
          if (drainResult.stoppedDueToRateLimit) {
            return _yieldRateLimit(
              jobId: jobId,
              outboxResult: drainResult,
              pull: pull,
            );
          }
        }

        if (adapter.resource == "collection") {
          _emit(
            _currentState.copyWith(collectionItemsSynced: result.itemsUpdated),
          );
        } else if (adapter.resource == "pull_series") {
          _emit(
            _currentState.copyWith(pullListSeriesSynced: result.itemsUpdated),
          );
        } else if (adapter.resource == "pull_issues") {
          _emit(
            _currentState.copyWith(pullListIssuesSynced: result.itemsUpdated),
          );
        } else if (adapter.resource == "wishlist") {
          _emit(
            _currentState.copyWith(wishlistItemsSynced: result.itemsUpdated),
          );
        }
      }

      if (drainResult!.conflictCount > 0) {
        AppPerformanceMetrics.instance.recordConflict(
          count: drainResult.conflictCount,
        );
      }

      if (jobId != null) {
        await _jobDao.completeJob(jobId);
      }

      final hasErrors = adapterResults.values.any((r) => !r.isSuccess);

      // A large library takes more than one run. The next one continues where
      // this one stopped.
      if (!hasErrors &&
          (stoppedEarly || adapterResults.values.any((r) => !r.isComplete))) {
        scheduleSync(
          debounce: const Duration(minutes: 1),
          reason: "continue",
          pull: SyncPull.ifStale,
        );
      }
      final now = DateTime.now().toUtc();

      _emit(
        _currentState.copyWith(
          status: hasErrors ? SyncStatus.error : SyncStatus.success,
          currentPhase: hasErrors ? "Completed with errors" : "Idle",
          lastSyncedAt: now,
          errorMessage: hasErrors
              ? adapterResults.values
                    .firstWhere((r) => !r.isSuccess)
                    .errorMessage
              : null,
        ),
      );

      return SyncEngineRunResult(
        status: hasErrors ? SyncEngineStatus.failed : SyncEngineStatus.success,
        outboxResult: drainResult,
        adapterResults: adapterResults,
      );
    } catch (e, st) {
      AppLogger.error("SyncEngine runDueWork failed", error: e, stackTrace: st);
      criticalError = e.toString();
      if (jobId != null) {
        await _jobDao.failJob(jobId, error: criticalError);
      }
      _emit(
        _currentState.copyWith(
          status: SyncStatus.error,
          currentPhase: "Failed",
          errorMessage: criticalError,
        ),
      );
      return SyncEngineRunResult(
        status: SyncEngineStatus.failed,
        outboxResult: drainResult,
        adapterResults: adapterResults,
        errorMessage: criticalError,
      );
    } finally {
      heartbeatTimer.cancel();
      await _leaseDao.release(leaseName, _runnerId);
    }
  }

  /// Yields a run due to an active rate-limit cooldown: the durable job is
  /// rescheduled with a `notBefore` equal to the reset time so neither the
  /// foreground nor the Workmanager continuation fires into the blackout
  /// ([SyncJobDao.failJob] with `retryAt` keeps the job `pending`).
  Future<SyncEngineRunResult> _yieldRateLimit({
    String? jobId,
    DateTime? retryAt,
    OutboxDrainResult? outboxResult,
    required SyncPull pull,
  }) async {
    final until =
        retryAt ??
        _scheduler?.rateLimitedUntil ??
        DateTime.now().toUtc().add(_rateLimitFallbackDelay);

    if (jobId != null) {
      await _jobDao.failJob(
        jobId,
        error: "Rate limit exhausted; waiting until reset",
        retryAt: until,
      );
    }

    _emit(
      _currentState.copyWith(
        status: SyncStatus.error,
        currentPhase: "Rate limit reached",
        errorMessage: "Metron asked for a pause. Syncing goes on by itself.",
      ),
    );
    scheduleSync(
      debounce: until.difference(DateTime.now()) + const Duration(seconds: 2),
      reason: "rate_limit_over",
      pull: pull == SyncPull.none ? pull : SyncPull.ifStale,
    );

    return SyncEngineRunResult(
      status: SyncEngineStatus.yieldedRateLimit,
      outboxResult: outboxResult,
      errorMessage: "Rate-limited until ${until.toIso8601String()}",
    );
  }

  void dispose() {
    _isDisposed = true;
    _debounceTimer?.cancel();
    _outboxSub?.cancel();
    _stateController.close();
  }
}
