import 'package:flutter/services.dart';

/// The single foreground entry point for every QLDT sync initiated by BPA.
///
/// The Android side shares the same lease with widget/background workers, so
/// a visible WebView sync cannot race a native headless sync.
enum QldtSyncSource {
  firstLogin,
  accountSync,
  pullToRefresh,
  background,
  widget,
}

final class QldtSyncCoordinator {
  QldtSyncCoordinator._();

  static final QldtSyncCoordinator instance = QldtSyncCoordinator._();
  static const MethodChannel _channel = MethodChannel('better_phenikaa/qldt_engine');

  bool _running = false;
  QldtSyncSource? _activeSource;
  int _runId = 0;

  bool get isRunning => _running;
  QldtSyncSource? get activeSource => _activeSource;

  /// Rejects duplicate work instead of allowing two QLDT requests to overlap.
  /// The Android lease coordinates this lock with WorkManager and widget sync.
  Future<bool> run(
    QldtSyncSource source,
    Future<void> Function() operation,
  ) async {
    if (_running) return false;
    final runId = ++_runId;
    _running = true;
    _activeSource = source;
    var nativeLease = false;
    try {
      try {
        nativeLease = await _channel.invokeMethod<bool>('acquire') ?? false;
      } on MissingPluginException {
        // Web/other platforms have no Android worker to coordinate with.
        nativeLease = true;
      }
      if (!nativeLease || runId != _runId) return false;
      await operation();
      return true;
    } finally {
      if (nativeLease) {
        try {
          await _channel.invokeMethod<void>('release');
        } on MissingPluginException {
          // No native lease exists on this platform.
        } on PlatformException {
          // Releasing the in-process lock must not mask the sync result.
        }
      }
      if (runId == _runId) {
        _running = false;
        _activeSource = null;
      }
    }
  }
}
