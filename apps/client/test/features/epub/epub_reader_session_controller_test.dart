import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_session_controller.dart';

void main() {
  group('EpubReaderSessionController', () {
    late DateTime now;
    late EpubReaderSessionController controller;

    setUp(() {
      now = DateTime.utc(2026, 12, 10);
      controller = EpubReaderSessionController(clock: () => now);
    });

    test('não estima tempo antes de haver avanço mensurável', () {
      controller.onProgressChanged(0.20);
      now = now.add(const Duration(minutes: 2));

      expect(controller.estimatedRemainingLabel(0.20), isNull);
    });

    test('estima o tempo restante com base no ritmo da sessão', () {
      controller.onProgressChanged(0.20);
      now = now.add(const Duration(minutes: 2));
      controller.onProgressChanged(0.30);
      now = now.add(const Duration(minutes: 2));

      expect(controller.estimatedRemainingLabel(0.40), '~12 min restantes');
    });

    test('reinicia a amostra quando o leitor volta para posição anterior', () {
      controller.onProgressChanged(0.60);
      now = now.add(const Duration(minutes: 2));
      controller.onProgressChanged(0.70);
      now = now.add(const Duration(minutes: 1));
      controller.onProgressChanged(0.25);

      expect(controller.estimatedRemainingLabel(0.25), isNull);
    });

    test('não conta o tempo em segundo plano na estimativa', () {
      controller.onProgressChanged(0.20);
      now = now.add(const Duration(minutes: 2));
      controller.onProgressChanged(0.30);
      controller.setActive(false);

      now = now.add(const Duration(hours: 1));
      controller.setActive(true);
      now = now.add(const Duration(minutes: 2));

      expect(controller.estimatedRemainingLabel(0.40), '~12 min restantes');
    });

    test('descarta os dados temporais ao reiniciar a sessão', () {
      controller.onProgressChanged(0.20);
      now = now.add(const Duration(minutes: 2));
      controller.onProgressChanged(0.30);

      controller.reset();

      expect(controller.estimatedRemainingLabel(0.40), isNull);
    });
  });
}
