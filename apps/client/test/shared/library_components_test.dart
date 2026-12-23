import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:meu_acervo/shared/widgets/book_details_header.dart';
import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:meu_acervo/shared/widgets/library_notice.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

void main() {
  test('subtítulo agrupa exemplares sem atribuir estante única ao grupo', () {
    expect(
      bookSubtitle(author: ' Ana ', copies: 2, shelf: 'Sala'),
      'Ana · 2 exemplares',
    );
    expect(bookSubtitle(author: null, copies: 1, shelf: '  '), 'Sem estante');
  });
  testWidgets('estante ausente ou vazia fica sem seleção inválida', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShelfSelector(
            options: const {'x': ' '},
            value: 'x',
            onChanged: (_) => fail('estante inválida'),
          ),
        ),
      ),
    );
    expect(find.text('Sem estante'), findsOneWidget);
    expect(
      tester
          .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
          .onChanged,
      isNull,
    );
  });
  testWidgets(
    'aviso de erro permite tentar novamente sem mostrar estado vazio',
    (tester) async {
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LibraryResultsState(
              loading: false,
              error: 'Falhou',
              noMatches: true,
              retry: () => retries++,
            ),
          ),
        ),
      );
      expect(find.text('Nenhum livro encontrado.'), findsNothing);
      await tester.tap(find.text('Tentar novamente'));
      expect(retries, 1);
    },
  );
  testWidgets(
    'detalhes mantêm ações visíveis com textos longos em tela estreita',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var edits = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  BookDetailsHeader(
                    title: 'Um título longo com várias palavras',
                    author: 'Nome do autor da edição',
                    cover: const SizedBox(width: 92, height: 129),
                    edit: () => edits++,
                    editCover: () {},
                    coverStatus: const Text('Em revisão'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('Editar informações'), 120);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar informações'));
      expect(edits, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final grid in [false, true]) {
    testWidgets('cartões com fonte ampliada em 320px, grade $grid', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = -1;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: LibraryView(
                header: const [],
                grid: grid,
                count: 1000,
                title: (i) => 'Uma longa história sobre livros e leituras $i',
                subtitle: (_) => 'Autor e estante com nomes longos',
                cover: (_, width) => SizedBox(
                  width: width,
                  height: width * bookCoverHeightFactor,
                  child: const BookCoverPlaceholder(
                    title: 'Título muito longo',
                  ),
                ),
                open: (i) =>
                    () => opened = i,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(LibraryBookCard).evaluate().length, lessThan(30));
      await tester.tap(find.byType(LibraryBookCard).first);
      expect(opened, 0);
    });
  }
}
