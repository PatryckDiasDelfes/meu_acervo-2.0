import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/services/platform/epub_reader_text_selection_service.dart';

/// Converte resultados das ações sobre o trecho selecionado em feedback de UI.
class EpubReaderSelectionActionsController {
  const EpubReaderSelectionActionsController({
    required this.selection,
    required this.copy,
    required this.share,
    required this.lookup,
    required this.isMounted,
    required this.onMessage,
  });

  final EpubTextSelection? Function() selection;
  final Future<bool> Function(EpubTextSelection? selection) copy;
  final Future<EpubReaderTextActionResult?> Function(
    EpubTextSelection? selection,
  )
  share;
  final Future<EpubReaderTextActionResult?> Function(
    EpubTextSelection? selection, {
    required bool translate,
  })
  lookup;
  final bool Function() isMounted;
  final void Function(String message) onMessage;

  Future<void> copySelectedText() async {
    final copied = await copy(selection());
    if (copied && isMounted()) {
      onMessage('Trecho copiado para a área de transferência.');
    }
  }

  Future<void> shareSelectedText() async {
    final result = await share(selection());
    if (!isMounted()) return;
    if (result == EpubReaderTextActionResult.copiedFallback) {
      onMessage('Compartilhamento nativo indisponível; trecho copiado.');
    }
  }

  Future<void> lookupSelectedText({required bool translate}) async {
    final result = await lookup(selection(), translate: translate);
    if (result == null || !isMounted()) return;

    switch (result) {
      case EpubReaderTextActionResult.invalidWord:
        onMessage('Selecione uma palavra para consultar o dicionário.');
      case EpubReaderTextActionResult.tooLong:
        onMessage('Selecione até 1.500 caracteres para traduzir.');
      case EpubReaderTextActionResult.failed:
        onMessage('Não foi possível abrir a consulta no navegador.');
      case EpubReaderTextActionResult.opened:
      case EpubReaderTextActionResult.copiedFallback:
        break;
    }
  }
}

