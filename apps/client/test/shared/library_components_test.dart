import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:meu_acervo/shared/widgets/book_details_header.dart';
import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:meu_acervo/shared/widgets/library_screen.dart';
import 'package:meu_acervo/shared/widgets/library_notice.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

void _retry() {}

void main() {
  testWidgets('busca aguarda a pausa de digitação e consolida consultas', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryHeader(
            status: 'Acervo local',
            collections: const {'main': 'Meu Acervo'},
            selected: 'main',
            count: 3,
            select: (_) {},
            create: () {},
            batch: null,
            organize: null,
            summary: null,
            empty: false,
            searchable: true,
            query: '',
            search: queries.add,
            shelves: const [],
            shelf: null,
            filter: (_) {},
            descending: false,
            sort: () {},
            grid: false,
            toggle: () {},
            columns: 2,
            resize: (_) {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), 'O Hobbit');
    await tester.pump(const Duration(milliseconds: 299));
    expect(queries, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    expect(queries, ['O Hobbit']);
  });

  testWidgets('limpa a busca imediatamente e cancela o debounce pendente', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryHeader(
            status: 'Acervo local',
            collections: const {'main': 'Meu Acervo'},
            selected: 'main',
            count: 3,
            select: (_) {},
            create: () {},
            batch: null,
            organize: null,
            summary: null,
            empty: false,
            searchable: true,
            query: '',
            search: queries.add,
            shelves: const [],
            shelf: null,
            filter: (_) {},
            descending: false,
            sort: () {},
            grid: false,
            toggle: () {},
            columns: 2,
            resize: (_) {},
          ),
        ),
      ),
    );

    final field = find.byType(TextFormField);
    await tester.enterText(field, 'O Hobbit');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('Limpar busca'));
    await tester.pump();

    expect(queries, ['']);
    expect(tester.widget<TextFormField>(field).controller!.text, isEmpty);
    await tester.pump(const Duration(milliseconds: 300));
    expect(queries, ['']);
  });

  testWidgets('reinicia a espera quando a pessoa continua digitando', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryHeader(
            status: 'Acervo local',
            collections: const {'main': 'Meu Acervo'},
            selected: 'main',
            count: 3,
            select: (_) {},
            create: () {},
            batch: null,
            organize: null,
            summary: null,
            empty: false,
            searchable: true,
            query: '',
            search: queries.add,
            shelves: const [],
            shelf: null,
            filter: (_) {},
            descending: false,
            sort: () {},
            grid: false,
            toggle: () {},
            columns: 2,
            resize: (_) {},
          ),
        ),
      ),
    );

    final field = find.byType(TextFormField);
    await tester.enterText(field, 'O Hob');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(field, 'O Hobbit');
    await tester.pump(const Duration(milliseconds: 299));
    expect(queries, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(queries, ['O Hobbit']);
  });
  testWidgets('capas possuem semântica acessível com título da obra', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LibraryBookCard(
            title: 'O Hobbit',
            subtitle: 'J. R. R. Tolkien',
            cover: const SizedBox(width: 56, height: 80),
            open: () {},
            grid: false,
          ),
        ),
      ),
    );

    final coverSemantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Capa de O Hobbit',
      ),
    );
    expect(coverSemantics.properties.image, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('estado vazio e erro usam sinais visuais distintos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LibraryNotice(message: 'Nenhum livro encontrado.'),
              LibraryNotice(
                message: 'Não foi possível carregar.',
                retry: _retry,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text('Nenhum livro encontrado.'), findsOneWidget);
    expect(find.text('Não foi possível carregar.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('Editar livro'), 120);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar livro'));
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
