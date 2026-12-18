import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/services/platform/epub_reader_text_selection_service.dart';
import 'package:meu_acervo/features/epub/controllers/reader/epub_reader_selection_actions_controller.dart';

void main() {
  group('EpubReaderSelectionActionsController', () {
    late EpubTextSelection selection;
    late List<String> messages;
    late EpubReaderTextActionResult? lookupResult;
    late EpubReaderTextActionResult? shareResult;
    late EpubReaderSelectionActionsController controller;

    setUp(() {
      selection = EpubTextSelection(
        selectedText: 'trecho selecionado',
        selectionCfi: 'epubcfi(/6/2)',
      );
      messages = [];
      lookupResult = EpubReaderTextActionResult.opened;
      shareResult = EpubReaderTextActionResult.copiedFallback;
      controller = EpubReaderSelectionActionsController(
        selection: () => selection,
        copy: (_) async => true,
        share: (_) async => shareResult,
        lookup: (_, {required translate}) async => lookupResult,
        isMounted: () => true,
        onMessage: messages.add,
      );
    });

    test('confirma cópia e fallback de compartilhamento', () async {
      await controller.copySelectedText();
      await controller.shareSelectedText();

      expect(messages, [
        'Trecho copiado para a área de transferência.',
        'Compartilhamento nativo indisponível; trecho copiado.',
      ]);
    });

    test('traduz resultados de dicionário e tradução em mensagens', () async {
      lookupResult = EpubReaderTextActionResult.invalidWord;
      await controller.lookupSelectedText(translate: false);

      lookupResult = EpubReaderTextActionResult.tooLong;
      await controller.lookupSelectedText(translate: true);

      lookupResult = EpubReaderTextActionResult.failed;
      await controller.lookupSelectedText(translate: true);

      expect(messages, [
        'Selecione uma palavra para consultar o dicionário.',
        'Selecione até 1.500 caracteres para traduzir.',
        'Não foi possível abrir a consulta no navegador.',
      ]);
    });

    test('não mostra mensagem para ações abertas com sucesso', () async {
      lookupResult = EpubReaderTextActionResult.opened;
      shareResult = EpubReaderTextActionResult.opened;

      await controller.lookupSelectedText(translate: false);
      await controller.shareSelectedText();

      expect(messages, isEmpty);
    });
  });
}

