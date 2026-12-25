import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/shared/domain/library_search.dart';

void main() {
  group('LibrarySearch', () {
    final document = LibrarySearch.document([
      '  O Livro das Sombras ',
      'Autora Exemplo',
      'Edição especial',
      'Editora Horizonte',
      '978-85-0000-0000-0',
      'Estante Fantasia',
    ]);

    test('normaliza caixa e espaços sem alterar o conteúdo pesquisável', () {
      expect(LibrarySearch.normalize('  LIVRO  '), 'livro');
      expect(LibrarySearch.contains(document, ' LIVRO '), isTrue);
      expect(LibrarySearch.contains(document, 'AUTORA EXEMPLO'), isTrue);
      expect(LibrarySearch.contains(document, 'edição especial'), isTrue);
      expect(LibrarySearch.contains(document, 'Editora Horizonte'), isTrue);
      expect(LibrarySearch.contains(document, '978-85-0000-0000-0'), isTrue);
      expect(LibrarySearch.contains(document, 'Estante Fantasia'), isTrue);
    });

    test('mantém busca por frase e resultado vazio para termo ausente', () {
      expect(LibrarySearch.contains(document, 'livro das sombras'), isTrue);
      expect(LibrarySearch.contains(document, 'não cadastrado'), isFalse);
      expect(LibrarySearch.contains(document, ''), isTrue);
    });

    test('agrupa sem perder nem duplicar os itens de cada edição', () {
      final groups = LibrarySearch.groupBy([
        'edicao-a-1',
        'edicao-b-1',
        'edicao-a-2',
      ], (item) => item.substring(0, 8));
      expect(groups.keys, ['edicao-a', 'edicao-b']);
      expect(groups['edicao-a'], ['edicao-a-1', 'edicao-a-2']);
      expect(groups.values.expand((items) => items).length, 3);
    });

    test('ordena títulos de forma determinística', () {
      final titles = ['Zebra', 'Alfa', 'Livro']
        ..sort(LibrarySearch.compareTitles);
      expect(titles, ['Alfa', 'Livro', 'Zebra']);
    });

    test('ordena por título, edição, ISBN e exemplar como o SQL', () {
      final rows =
          [
            (title: 'One Piece', label: 'Vol. 2', isbn: '9782', id: 'copy-b'),
            (title: 'One Piece', label: 'Vol. 1', isbn: '9781', id: 'copy-c'),
            (title: 'Bleach', label: 'Vol. 1', isbn: '9780', id: 'copy-a'),
            (title: 'One Piece', label: 'Vol. 1', isbn: '9781', id: 'copy-a'),
          ]..sort(
            (a, b) => LibrarySearch.compareLibraryEntries(
              titleA: a.title,
              labelA: a.label,
              isbnA: a.isbn,
              idA: a.id,
              titleB: b.title,
              labelB: b.label,
              isbnB: b.isbn,
              idB: b.id,
            ),
          );
      expect(rows.map((row) => row.id), [
        'copy-a',
        'copy-a',
        'copy-c',
        'copy-b',
      ]);
    });
  });
}
