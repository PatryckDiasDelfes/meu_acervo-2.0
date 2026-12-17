import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:meu_acervo/features/epub/presentation/controller/epub_reader_navigation_controller.dart';

void main() {
  group('EpubReaderNavigationController', () {
    late String? displayedCfi;
    late String? searchedQuery;
    late EpubReaderNavigationController controller;

    setUp(() {
      displayedCfi = null;
      searchedQuery = null;
      controller = EpubReaderNavigationController(
        search: (query) async {
          searchedQuery = query;
          return const [];
        },
        displayCfi: (cfi) => displayedCfi = cfi,
      );
    });

    test('normaliza a consulta antes de chamar a engine', () async {
      final results = await controller.searchBook('  termo de busca  ');

      expect(results, isEmpty);
      expect(searchedQuery, 'termo de busca');
    });

    test('não executa pesquisa vazia', () async {
      final results = await controller.searchBook('   ');

      expect(results, isEmpty);
      expect(searchedQuery, isNull);
    });

    test('navega para um CFI normalizado', () {
      controller.navigateTo('  epubcfi(/6/8)  ');

      expect(displayedCfi, 'epubcfi(/6/8)');
    });

    test('ignora CFI vazio', () {
      controller.navigateTo('   ');

      expect(displayedCfi, isNull);
    });

    test('inicia com capítulos vazios', () {
      expect(controller.chapters, isEmpty);
    });

    test('aceita uma lista vazia de capítulos sem mutabilidade externa', () {
      controller.setChapters(const []);

      expect(controller.chapters, isEmpty);
    });
  });
}
