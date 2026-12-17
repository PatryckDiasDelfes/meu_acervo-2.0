import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_controls_controller.dart';

void main() {
  group('EpubReaderControlsController', () {
    late DateTime now;
    late EpubReaderControlsController controller;

    setUp(() {
      now = DateTime.utc(2026, 12, 17);
      controller = EpubReaderControlsController(
        initiallyVisible: false,
        clock: () => now,
      );
    });

    test('alterna controles somente em toque curto na região central', () {
      controller.onTouchDown(0.5, 0.5);
      now = now.add(const Duration(milliseconds: 120));

      expect(
        controller.onTouchUp(0.5, 0.5, selectionActive: false),
        isTrue,
      );
    });

    test('ignora toque com deslocamento', () {
      controller.onTouchDown(0.5, 0.5);
      now = now.add(const Duration(milliseconds: 100));

      expect(
        controller.onTouchUp(0.6, 0.5, selectionActive: false),
        isFalse,
      );
    });

    test('ignora toque longo e toque durante seleção', () {
      controller.onTouchDown(0.5, 0.5);
      now = now.add(const Duration(milliseconds: 400));
      expect(
        controller.onTouchUp(0.5, 0.5, selectionActive: false),
        isFalse,
      );

      controller.onTouchDown(0.5, 0.5);
      expect(
        controller.onTouchUp(0.5, 0.5, selectionActive: true),
        isFalse,
      );
    });

    test('restaura visibilidade anterior após seleção na Web', () {
      controller.onSelectionStarted(isWeb: true);
      expect(controller.isVisible, isTrue);

      controller.onSelectionCleared(isWeb: true);
      expect(controller.isVisible, isFalse);
    });

    test('mantém controles visíveis se já estavam abertos antes da seleção', () {
      controller.show();
      controller.onSelectionStarted(isWeb: true);
      controller.onSelectionCleared(isWeb: true);

      expect(controller.isVisible, isTrue);
    });

    test('não altera visibilidade por seleção em plataforma nativa', () {
      controller.onSelectionStarted(isWeb: false);
      controller.onSelectionCleared(isWeb: false);

      expect(controller.isVisible, isFalse);
    });
  });
}
