import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_reader_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('epub-library-test-');
    Hive.init(directory.path);
    SharedPreferences.setMockInitialValues({});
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
  testWidgets('abre o leitor acima da navegação global do aplicativo', (
    tester,
  ) async {
    final library = await Hive.openBox<dynamic>('epub_library_rootnav');
    await library.put('book-rootnav', {
      'id': 'book-rootnav',
      'title': 'Livro em tela integral',
      'name': 'Livro em tela integral.epub',
      'bytes': Uint8List(0),
      'metadataLoaded': true,
      'progress': 0.0,
    });

    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: const SizedBox(
            height: 60,
            child: Center(child: Text('NAVEGAÇÃO GLOBAL')),
          ),
          body: EpubLibraryPage(
            accountId: 'rootnav',
            readerPageOverride: const Scaffold(
              body: Center(child: Text('LEITOR DE TESTE')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('NAVEGAÇÃO GLOBAL'), findsOneWidget);
    final bookTitle = find.text('Livro em tela integral');
    await tester.ensureVisible(bookTitle);
    await tester.pump();
    await tester.tap(bookTitle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('LEITOR DE TESTE'), findsOneWidget);
    expect(find.text('NAVEGAÇÃO GLOBAL'), findsNothing);

    final readerContext = tester.element(find.byType(EpubReaderPage));
    Navigator.of(readerContext).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('NAVEGAÇÃO GLOBAL'), findsOneWidget);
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
}
