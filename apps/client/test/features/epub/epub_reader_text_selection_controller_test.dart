import 'package:flutter/services.dart';
import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_text_selection_controller.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_text_selection_service.dart';

class _FakeTextSelectionService extends EpubReaderTextSelectionService {
  _FakeTextSelectionService()
    : super(channel: const MethodChannel('test/epub_reader_selection'));

  String? copiedText;
  String? sharedText;
  String? sharedTitle;
  bool? sharedOnWeb;
  String? lookedUpText;
  bool? translated;

  @override
  Future<void> copy(String text) async {
    copiedText = text;
  }

  @override
  Future<EpubReaderTextActionResult> share({
    required String text,
    required String title,
    required bool isWeb,
  }) async {
    sharedText = text;
    sharedTitle = title;
    sharedOnWeb = isWeb;
    return EpubReaderTextActionResult.opened;
  }

  @override
  Future<EpubReaderTextActionResult> lookup({
    required String text,
    required bool translate,
  }) async {
    lookedUpText = text;
    translated = translate;
    return EpubReaderTextActionResult.opened;
  }
}

void main() {
  group('EpubReaderTextSelectionController', () {
    late _FakeTextSelectionService service;
    late EpubReaderTextSelectionController controller;

    setUp(() {
      service = _FakeTextSelectionService();
      controller = EpubReaderTextSelectionController(
        service: service,
        bookTitle: 'Livro de teste',
        isWeb: false,
      );
    });

    test('não executa cópia sem seleção válida', () async {
      expect(await controller.copy(null), isFalse);
      expect(service.copiedText, isNull);
    });

    test('copia o trecho aparado', () async {
      final selection = EpubTextSelection(
        selectedText: '  trecho selecionado  ',
        selectionCfi: 'epubcfi(/6/2)',
      );

      expect(await controller.copy(selection), isTrue);
      expect(service.copiedText, 'trecho selecionado');
    });

    test('compartilha com título do livro e plataforma atual', () async {
      final selection = EpubTextSelection(
        selectedText: 'trecho',
        selectionCfi: 'epubcfi(/6/2)',
      );

      final result = await controller.share(selection);

      expect(result, EpubReaderTextActionResult.opened);
      expect(service.sharedText, 'trecho');
      expect(service.sharedTitle, 'Livro de teste');
      expect(service.sharedOnWeb, isFalse);
    });

    test('não consulta texto vazio', () async {
      final selection = EpubTextSelection(
        selectedText: '   ',
        selectionCfi: 'epubcfi(/6/2)',
      );

      expect(
        await controller.lookup(selection, translate: true),
        isNull,
      );
      expect(service.lookedUpText, isNull);
    });

    test('encaminha a consulta e o modo de tradução', () async {
      final selection = EpubTextSelection(
        selectedText: 'palavra',
        selectionCfi: 'epubcfi(/6/2)',
      );

      final result = await controller.lookup(selection, translate: true);

      expect(result, EpubReaderTextActionResult.opened);
      expect(service.lookedUpText, 'palavra');
      expect(service.translated, isTrue);
    });
  });
}
