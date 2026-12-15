/// Owns the lifecycle of one QLĐT operation.
///
/// UI, WebView callbacks and Android background workers must report events to
/// an engine instead of inventing independent "ready/syncing/done" flags.
/// A run token prevents late callbacks from an older operation from mutating
/// the state of a newer one.
enum QldtEnginePhase {
  idle,
  waitingForPortal,
  checkingSession,
  fetchingRegistration,
  fetchingSchedule,
  verifying,
  committing,
  completed,
  failed,
  cancelled,
}

final class QldtEngineSnapshot {
  const QldtEngineSnapshot({
    required this.runId,
    required this.phase,
    this.errorCode,
  });

  final int runId;
  final QldtEnginePhase phase;
  final String? errorCode;

  bool get isTerminal =>
      phase == QldtEnginePhase.completed ||
      phase == QldtEnginePhase.failed ||
      phase == QldtEnginePhase.cancelled;

  bool get isRunning => !isTerminal && phase != QldtEnginePhase.idle;
}

/// Single-run state machine for the QLĐT integration boundary.
///
/// This class deliberately does not know about URLs, DOM selectors, WebView
/// lifecycle, HTTP implementation or UI. Those are transport/presentation
/// details; they must not become the engine's source of truth.
final class QldtEngine {
  int _nextRunId = 0;
  QldtEngineSnapshot _snapshot = const QldtEngineSnapshot(
    runId: 0,
    phase: QldtEnginePhase.idle,
  );

  QldtEngineSnapshot get snapshot => _snapshot;
  bool get isRunning => _snapshot.isRunning;

  /// Returns whether a navigation belongs to the authenticated portal origin.
  ///
  /// Paths, query strings, fragments and page titles are intentionally ignored:
  /// they are presentation details and may change without changing the API.
  bool shouldProbePortal({
    required String? url,
    required String portalHost,
    required bool authenticatedContext,
  }) {
    if (!authenticatedContext || url == null) return false;
    final uri = Uri.tryParse(url);
    return uri != null &&
        uri.host.toLowerCase() == portalHost.toLowerCase();
  }

  /// Starts a run. Returns null when another run is already active.
  int? begin() {
    if (isRunning) return null;
    final runId = ++_nextRunId;
    _snapshot = QldtEngineSnapshot(
      runId: runId,
      phase: QldtEnginePhase.waitingForPortal,
    );
    return runId;
  }

  /// Moves the active run forward. Stale and terminal callbacks are ignored.
  bool move(int runId, QldtEnginePhase phase) {
    if (!_isCurrent(runId) || _snapshot.isTerminal) return false;
    if (phase == QldtEnginePhase.idle ||
        phase == QldtEnginePhase.completed ||
        phase == QldtEnginePhase.failed ||
        phase == QldtEnginePhase.cancelled) {
      return false;
    }
    if (!_canMove(_snapshot.phase, phase)) return false;
    _snapshot = QldtEngineSnapshot(runId: runId, phase: phase);
    return true;
  }

  bool complete(int runId) => _terminate(
    runId,
    QldtEnginePhase.completed,
  );

  bool fail(int runId, String code) => _terminate(
    runId,
    QldtEnginePhase.failed,
    errorCode: _safeCode(code),
  );

  bool cancel() {
    if (!isRunning) return false;
    return _terminate(_snapshot.runId, QldtEnginePhase.cancelled);
  }

  bool isCurrent(int runId) => _isCurrent(runId) && !_snapshot.isTerminal;

  bool _isCurrent(int runId) => runId > 0 && _snapshot.runId == runId;

  bool _terminate(
    int runId,
    QldtEnginePhase phase, {
    String? errorCode,
  }) {
    if (!isCurrent(runId)) return false;
    _snapshot = QldtEngineSnapshot(
      runId: runId,
      phase: phase,
      errorCode: errorCode,
    );
    return true;
  }

  bool _canMove(QldtEnginePhase from, QldtEnginePhase to) {
    if (from == to) return true;
    return switch (from) {
      QldtEnginePhase.idle => false,
      QldtEnginePhase.waitingForPortal =>
        to == QldtEnginePhase.checkingSession,
      QldtEnginePhase.checkingSession =>
        to == QldtEnginePhase.waitingForPortal ||
            to == QldtEnginePhase.fetchingRegistration,
      QldtEnginePhase.fetchingRegistration =>
        to == QldtEnginePhase.checkingSession ||
            to == QldtEnginePhase.fetchingSchedule ||
            to == QldtEnginePhase.verifying,
      QldtEnginePhase.fetchingSchedule =>
        to == QldtEnginePhase.checkingSession ||
            to == QldtEnginePhase.verifying,
      QldtEnginePhase.verifying =>
        to == QldtEnginePhase.committing,
      QldtEnginePhase.committing => false,
      QldtEnginePhase.completed ||
      QldtEnginePhase.failed ||
      QldtEnginePhase.cancelled => false,
    };
  }

  String _safeCode(String code) {
    final normalized = code.toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9_]+'),
      '_',
    );
    return normalized.isEmpty ? 'FAILED' : normalized.substring(
      0,
      normalized.length > 48 ? 48 : normalized.length,
    );
  }
}
