import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/presentation/services/epub_reader_text_selection_service.dart';

void main() {
  group('EpubReaderTextSelectionService', () {
    const service = EpubReaderTextSelectionService(
      channel: MethodChannel('test/epub_reader'),
    );

    test('rejects dictionary queries containing multiple words', () async {
      final result = await service.lookup(
        text: 'duas palavras',
        translate: false,
      );

      expect(result, EpubReaderTextActionResult.invalidWord);
    });

    test('rejects dictionary queries containing punctuation', () async {
      final result = await service.lookup(
        text: 'palavra!',
        translate: false,
      );

      expect(result, EpubReaderTextActionResult.invalidWord);
    });

    test('accepts a single word for dictionary lookup validation', () async {
      final result = await service.lookup(
        text: 'biblioteca',
        translate: false,
      );

      expect(
        result,
        anyOf(
          EpubReaderTextActionResult.opened,
          EpubReaderTextActionResult.failed,
        ),
      );
    });

    test('rejects translations longer than 1500 characters', () async {
      final result = await service.lookup(
        text: List.filled(1501, 'a').join(),
        translate: true,
      );

      expect(result, EpubReaderTextActionResult.tooLong);
    });
  });
}
