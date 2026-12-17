import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/presentation/services/epub_reader_text_selection_service.dart';

/// Coordena ações sobre o texto selecionado sem acoplar regras à Page.
class EpubReaderTextSelectionController {
  const EpubReaderTextSelectionController({
    required this.service,
    required this.bookTitle,
    required this.isWeb,
  });

  final EpubReaderTextSelectionService service;
  final String bookTitle;
  final bool isWeb;

  String? _selectedText(EpubTextSelection? selection) {
    final text = selection?.selectedText.trim();
    return text == null || text.isEmpty ? null : text;
  }

  Future<bool> copy(EpubTextSelection? selection) async {
    final text = _selectedText(selection);
    if (text == null) return false;
    await service.copy(text);
    return true;
  }

  Future<EpubReaderTextActionResult?> share(
    EpubTextSelection? selection,
  ) async {
    final text = _selectedText(selection);
    if (text == null) return null;
    return service.share(text: text, title: bookTitle, isWeb: isWeb);
  }

  Future<EpubReaderTextActionResult?> lookup(
    EpubTextSelection? selection, {
    required bool translate,
  }) async {
    final text = _selectedText(selection);
    if (text == null) return null;
    return service.lookup(text: text, translate: translate);
  }
}
