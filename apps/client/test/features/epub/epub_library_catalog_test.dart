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

      expect(books.map((book) => book['id']), [
        'recente',
        'intermediario',
        'antigo',
      ]);
    });

    test('não altera a coleção original', () {
      final original = [
        {'id': 'antigo', 'addedAt': '2026-01-01T10:00:00.000'},
        {'id': 'recente', 'addedAt': '2026-12-01T10:00:00.000'},
      ];

      orderEpubBooks(original);

      expect(original.map((book) => book['id']), ['antigo', 'recente']);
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
      expect(
        filterEpubBooks(books, EpubReadingStatus.reading)
            .map((book) => book['id']),
        ['em-leitura'],
      );
    });

    test('filtra livros concluídos', () {
      expect(
        filterEpubBooks(books, EpubReadingStatus.finished)
            .map((book) => book['id']),
        ['concluido'],
      );
    });

    test('filtra livros ainda não iniciados', () {
      expect(
        filterEpubBooks(books, EpubReadingStatus.unread)
            .map((book) => book['id']),
        ['nao-iniciado'],
      );
    });
  });
}
