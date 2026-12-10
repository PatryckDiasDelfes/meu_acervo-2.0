import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_annotation_controller.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_annotation_export_service.dart';

/// Orquestra ações de anotação entre engine, persistência e exportação.
class EpubReaderAnnotationCoordinator {
  EpubReaderAnnotationCoordinator({
    required this.annotations,
    required this.engine,
    required this.exportService,
    required this.bookId,
    required this.bookTitle,
    required this.isMounted,
    required this.onSelectionCleared,
    required this.onMessage,
  });

  final EpubReaderAnnotationController annotations;
  final EpubController engine;
  final EpubReaderAnnotationExportService exportService;
  final String bookId;
  final String bookTitle;
  final bool Function() isMounted;
  final void Function() onSelectionCleared;
  final void Function(String message) onMessage;

  Future<void> addBookmark() async {
    try {
      final location = await engine.getCurrentLocation();
      final saved = await annotations.addBookmark(location);
      if (!isMounted()) return;
      onMessage(saved ? 'Marcador salvo.' : 'Esta posição já está marcada.');
    } catch (_) {
      if (isMounted()) {
        onMessage('Não foi possível salvar o marcador.');
      }
    }
  }

  Future<void> saveAnnotation({
    required EpubTextSelection? selection,
    required bool underline,
    required int color,
  }) async {
    if (selection == null || selection.selectedText.trim().isEmpty) return;
    try {
      await annotations.saveAnnotation(
        cfi: selection.selectionCfi,
        text: selection.selectedText,
        underline: underline,
        color: color,
      );
      engine.clearSelection();
      if (isMounted()) onSelectionCleared();
    } catch (_) {
      if (isMounted()) {
        onMessage('Não foi possível salvar a anotação.');
      }
    }
  }

  Future<void> restoreAnnotations() => annotations.restoreAnnotations();

  Future<void> exportAnnotations() async {
    final items = annotations
        .readAnnotations()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (items.isEmpty) {
      if (isMounted()) {
        onMessage('Este livro ainda não tem notas ou destaques.');
      }
      return;
    }
    final exported = await exportService.export(
      bookId: bookId,
      title: bookTitle,
      annotations: items,
    );
    if (isMounted()) {
      onMessage(
        exported
            ? 'Arquivo Markdown gerado.'
            : 'Não foi possível exportar as anotações.',
      );
    }
  }
}
