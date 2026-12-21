import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/epub/domain/epub_library_catalog.dart';
import 'package:meu_acervo/features/epub/domain/epub_status.dart';

void main() {
  group('ordenação da biblioteca EPUB', () {
    test('prioriza os livros adicionados mais recentemente', () {
      final books = orderEpubBooks([
        {'id': 'antigo', 'addedAt': '2026-01-01T10:00:00.000'},
        {'id': 'recente', 'addedAt': '2026-12-01T10:00:00.000'},
        {'id': 'intermediario', 'addedAt': '2026-06-01T10:00:00.000'},
      ]);

      expect(books[0]['id'], 'recente');
      expect(books[1]['id'], 'intermediario');
      expect(books[2]['id'], 'antigo');
    });

    test('não altera a coleção original', () {
      final original = [
        {'id': 'antigo', 'addedAt': '2026-01-01T10:00:00.000'},
        {'id': 'recente', 'addedAt': '2026-12-01T10:00:00.000'},
      ];

      orderEpubBooks(original);

      expect(original[0]['id'], 'antigo');
      expect(original[1]['id'], 'recente');
    });
  });

  group('filtro da biblioteca EPUB', () {
    final books = [
      {'id': 'nao-iniciado', 'progress': 0.0},
      {'id': 'em-leitura', 'progress': 0.35},
      {'id': 'concluido', 'progress': 1.0},
    ];

    test('retorna todos os livros quando não há filtro', () {
      expect(filterEpubBooks(books, null), hasLength(3));
    });

    test('filtra livros em andamento', () {
      final result = filterEpubBooks(books, EpubReadingStatus.reading);
      expect(result, hasLength(1));
      expect(result.single['id'], 'em-leitura');
    });

    test('filtra livros concluídos', () {
      final result = filterEpubBooks(books, EpubReadingStatus.finished);
      expect(result, hasLength(1));
      expect(result.single['id'], 'concluido');
    });

    test('filtra livros ainda não iniciados', () {
      final result = filterEpubBooks(books, EpubReadingStatus.unread);
      expect(result, hasLength(1));
      expect(result.single['id'], 'nao-iniciado');
    });
  });
}
