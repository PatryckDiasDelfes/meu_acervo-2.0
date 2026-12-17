import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_lifecycle_controller.dart';

void main() {
  group('EpubReaderLifecycleController', () {
    late DateTime now;
    late int clockUpdates;
    late EpubReaderLifecycleController controller;

    setUp(() {
      now = DateTime.utc(2026, 12, 17, 10);
      clockUpdates = 0;
      controller = EpubReaderLifecycleController(
        clock: () => now,
        onClockChanged: () => clockUpdates++,
      );
    });

    tearDown(() => controller.dispose());

    test('inicia relógio somente quando ativo e habilitado', () {
      controller.syncClock(showClock: false);
      expect(controller.isClockRunning, isFalse);
      expect(clockUpdates, 0);

      controller.syncClock(showClock: true);
      expect(controller.isClockRunning, isTrue);
      expect(controller.clockNow, now);
      expect(clockUpdates, 1);
    });

    test('não cria relógios duplicados em atualizações repetidas', () {
      controller.syncClock(showClock: true);
      controller.syncClock(showClock: true);

      expect(controller.isClockRunning, isTrue);
      expect(clockUpdates, 1);
    });

    test('pausa o relógio em segundo plano e retoma ao voltar', () {
      controller.syncClock(showClock: true);
      controller.setActive(false, showClock: true);

      expect(controller.isActive, isFalse);
      expect(controller.isClockRunning, isFalse);

      now = now.add(const Duration(minutes: 2));
      controller.setActive(true, showClock: true);

      expect(controller.isActive, isTrue);
      expect(controller.isClockRunning, isTrue);
      expect(controller.clockNow, now);
      expect(clockUpdates, 2);
    });

    test('encerra o relógio ao desabilitar a preferência', () {
      controller.syncClock(showClock: true);
      controller.syncClock(showClock: false);

      expect(controller.isClockRunning, isFalse);
    });

    test('dispose encerra o timer e impede reinicialização', () {
      controller.syncClock(showClock: true);
      controller.dispose();
      controller.syncClock(showClock: true);

      expect(controller.isClockRunning, isFalse);
    });
  });
}
