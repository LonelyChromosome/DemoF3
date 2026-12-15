import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:better_phenikaa_schedule/features/dang_nhap_qldt/qldt_sync_coordinator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QldtSyncCoordinator', () {
    test('allows only one active sync across entry points', () async {
      final coordinator = QldtSyncCoordinator.instance;
      final entered = Completer<void>();
      final release = Completer<void>();
      final first = coordinator.run(QldtSyncSource.firstLogin, () async {
        entered.complete();
        await release.future;
      });
      await entered.future;

      final second = await coordinator.run(
        QldtSyncSource.pullToRefresh,
        () async {},
      );
      expect(second, isFalse);
      release.complete();
      expect(await first, isTrue);
      expect(coordinator.isRunning, isFalse);
    });

    test('releases the lock after an operation fails', () async {
      final coordinator = QldtSyncCoordinator.instance;
      await expectLater(
        coordinator.run(QldtSyncSource.accountSync, () async {
          throw StateError('expected');
        }),
        throwsStateError,
      );
      expect(coordinator.isRunning, isFalse);
    });
  });
}
