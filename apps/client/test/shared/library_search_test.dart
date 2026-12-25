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

    test('ordena títulos de forma determinística', () {
      final titles = ['Zebra', 'Alfa', 'Livro']..sort(
        LibrarySearch.compareTitles,
      );
      expect(titles, ['Alfa', 'Livro', 'Zebra']);
    });
  });
}
