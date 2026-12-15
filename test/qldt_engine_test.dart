import 'package:better_phenikaa_schedule/features/dang_nhap_qldt/qldt_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QldtEngine', () {
    test('recognizes the portal origin without depending on its page path', () {
      final engine = QldtEngine();

      for (final url in <String>[
        'https://qldtbeta.phenikaa-uni.edu.vn/',
        'https://qldtbeta.phenikaa-uni.edu.vn/dashboard',
        'https://qldtbeta.phenikaa-uni.edu.vn/new/route?view=schedule#today',
      ]) {
        expect(
          engine.shouldProbePortal(
            url: url,
            portalHost: 'qldtbeta.phenikaa-uni.edu.vn',
            authenticatedContext: true,
          ),
          isTrue,
        );
      }
      expect(
        engine.shouldProbePortal(
          url: 'https://login.microsoftonline.com/',
          portalHost: 'qldtbeta.phenikaa-uni.edu.vn',
          authenticatedContext: true,
        ),
        isFalse,
      );
      expect(
        engine.shouldProbePortal(
          url: 'https://qldtbeta.phenikaa-uni.edu.vn/dashboard',
          portalHost: 'qldtbeta.phenikaa-uni.edu.vn',
          authenticatedContext: false,
        ),
        isFalse,
      );
    });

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
