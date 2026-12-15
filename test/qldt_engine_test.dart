import 'package:better_phenikaa_schedule/features/dang_nhap_qldt/qldt_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QldtEngine', () {
    test('allows only one active run', () {
      final engine = QldtEngine();

      final first = engine.begin();

      expect(first, isNotNull);
      expect(engine.begin(), isNull);
      expect(engine.snapshot.phase, QldtEnginePhase.waitingForPortal);
    });

    test('rejects stale callbacks after a new run starts', () {
      final engine = QldtEngine();
      final first = engine.begin()!;

      expect(engine.cancel(), isTrue);
      final second = engine.begin()!;

      expect(engine.move(first, QldtEnginePhase.checkingSession), isFalse);
      expect(engine.isCurrent(first), isFalse);
      expect(engine.isCurrent(second), isTrue);
    });

    test('enforces the operation lifecycle', () {
      final engine = QldtEngine();
      final run = engine.begin()!;

      expect(engine.move(run, QldtEnginePhase.checkingSession), isTrue);
      expect(engine.move(run, QldtEnginePhase.fetchingRegistration), isTrue);
      expect(engine.move(run, QldtEnginePhase.fetchingSchedule), isTrue);
      expect(engine.move(run, QldtEnginePhase.verifying), isTrue);
      expect(engine.move(run, QldtEnginePhase.committing), isTrue);
      expect(engine.complete(run), isTrue);
      expect(engine.snapshot.phase, QldtEnginePhase.completed);
      expect(engine.fail(run, 'LATE_ERROR'), isFalse);
    });

    test('can recover when the portal runtime is temporarily unavailable', () {
      final engine = QldtEngine();
      final run = engine.begin()!;

      expect(engine.move(run, QldtEnginePhase.checkingSession), isTrue);
      expect(engine.move(run, QldtEnginePhase.waitingForPortal), isTrue);
      expect(engine.move(run, QldtEnginePhase.checkingSession), isTrue);
      expect(engine.move(run, QldtEnginePhase.fetchingRegistration), isTrue);
      expect(engine.move(run, QldtEnginePhase.checkingSession), isTrue);
      expect(engine.snapshot.phase, QldtEnginePhase.checkingSession);
    });

    test('records safe failure codes and prevents further transitions', () {
      final engine = QldtEngine();
      final run = engine.begin()!;

      expect(engine.fail(run, 'session expired!'), isTrue);
      expect(engine.snapshot.errorCode, 'SESSION_EXPIRED_');
      expect(engine.move(run, QldtEnginePhase.checkingSession), isFalse);
    });
  });
}
