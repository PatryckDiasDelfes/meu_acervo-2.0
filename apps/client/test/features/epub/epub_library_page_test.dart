import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-library-test-');
    Hive.init(directory.path);
    for (final (boxName, title) in [
      ('epub_library', 'Livro antigo'),
      ('epub_library_conta_a', 'Livro da conta A'),
      ('epub_library_conta_b', 'Livro da conta B'),
      ('epub_library_filtros', 'Livro para ler'),
    ]) {
      final box = await Hive.openBox<dynamic>(boxName);
      await box.put('book', {'id': 'book', 'name': title, 'progress': 0.0});
    }
    await Hive.box<dynamic>('epub_library_filtros').put('in-progress', {
      'id': 'in-progress',
      'name': 'Em andamento',
      'progress': .42,
    });
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('após trocar de conta, exibe somente os livros da conta ativa', (
    tester,
  ) async {
    Future<void> showLibrary(String accountId) async {
      await tester.pumpWidget(
        MaterialApp(
          home: EpubLibraryPage(key: ValueKey(accountId), accountId: accountId),
        ),
      );
      await tester.pumpAndSettle();
    }

    await showLibrary('conta_a');
    expect(find.text('Livro da conta A'), findsOneWidget);
    expect(find.text('Livro da conta B'), findsNothing);
    expect(find.text('Livro antigo'), findsNothing);

    await showLibrary('conta_b');
    expect(find.text('Livro da conta A'), findsNothing);
    expect(find.text('Livro da conta B'), findsOneWidget);
    expect(find.text('Livro antigo'), findsNothing);
  });
  testWidgets('troca layout e filtra por leitura na biblioteca da conta', (
    tester,
  ) async {
    final box = Hive.box<dynamic>('epub_library_filtros');
    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'filtros')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Em andamento'), findsOneWidget);
    expect(find.text('Importar EPUB'), findsOneWidget);
    expect(find.text('Paginômetro'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Lista'));
      await box.flush();
    });
    await tester.pumpAndSettle();
    expect(box.get('__layout'), 'list');
    expect(find.byType(SliverList), findsOneWidget);
    await tester.tap(find.text('Lendo'));
    await tester.pumpAndSettle();
    expect(find.text('Livro para ler'), findsNothing);
    expect(find.text('Em andamento'), findsOneWidget);
  });

  testWidgets('exibe estado vazio e ação de importar EPUB', (tester) async {
    await Hive.openBox<dynamic>('epub_library_vazia');
    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'vazia')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Importe um EPUB para começar sua biblioteca digital.'),
      findsOneWidget,
    );
    expect(find.text('Importar EPUB'), findsOneWidget);
    expect(find.text('Paginômetro'), findsOneWidget);
  });

  testWidgets('marca livro como lido pelo menu de opções', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'filtros')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Opções de Em andamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar como lido'));
    await tester.pumpAndSettle();

    expect(find.text('Em andamento'), findsOneWidget);
    expect(find.text('Lido · 100%'), findsOneWidget);
    expect(
      Hive.box<dynamic>('epub_library_filtros').get('in-progress')['finished'],
      isTrue,
    );
  });

  testWidgets('solicita confirmação antes de remover um livro', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'filtros')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Opções de Em andamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remover').last);
    await tester.pumpAndSettle();

    expect(find.text('Remover livro?'), findsOneWidget);
    expect(find.text('Em andamento'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Remover'));
    await tester.pumpAndSettle();

    expect(find.text('Em andamento'), findsNothing);
    expect(
      Hive.box<dynamic>('epub_library_filtros').containsKey('in-progress'),
      isFalse,
    );
  });

}
