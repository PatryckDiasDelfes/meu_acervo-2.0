import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _epubBytes(String chapter) {
  final archive = Archive();
  final entries = <String, String>{
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml':
        '<container><rootfiles><rootfile full-path="OPS/book.opf"/>'
        '</rootfiles></container>',
    'OPS/book.opf':
        '<package><manifest><item id="chapter" href="chapter.xhtml"/>'
        '</manifest><spine><itemref idref="chapter"/></spine></package>',
    'OPS/chapter.xhtml': '<html><body>$chapter</body></html>',
  };
  for (final entry in entries.entries) {
    archive.addFile(ArchiveFile.string(entry.key, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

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
    final rootnavLibrary = await Hive.openBox<dynamic>('epub_library_rootnav');
    await rootnavLibrary.put('__layout', 'list');
    await rootnavLibrary.put('book-rootnav', {
      'id': 'book-rootnav',
      'title': 'Livro em tela integral',
      'name': 'Livro em tela integral.epub',
      'bytes': Uint8List(0),
      'metadataLoaded': true,
      'progress': 0.0,
    });
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('importa vários EPUBs em um lote e ignora duplicatas', (
    tester,
  ) async {
    final first = _epubBytes('Primeiro livro');
    await Hive.openBox<dynamic>('epub_library_batch');
    await Hive.openBox<dynamic>('epub_import_queue_batch');
    await tester.pumpWidget(
      MaterialApp(
        home: EpubLibraryPage(
          accountId: 'batch',
          filePicker: () async => [
            for (var index = 0; index < 40; index++)
              XFile.fromData(
                index < 20
                    ? (index == 0 ? first : _epubBytes('Livro $index'))
                    : (index == 20 ? first : _epubBytes('Livro ${index - 20}')),
                name: 'livro-$index.epub',
              ),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Importar EPUBs'));
    await tester.tap(find.text('Importar EPUBs'));
    await tester.pump();
    await tester.runAsync(() async {
      final library = Hive.box<dynamic>('epub_library_batch');
      final queue = Hive.box<dynamic>('epub_import_queue_batch');
      for (var attempt = 0; attempt < 1000; attempt++) {
        final count = library.values
            .whereType<Map>()
            .where((book) => book['bytes'] is Uint8List)
            .length;
        if (count == 20 && queue.isEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();

    final box = Hive.box<dynamic>('epub_library_batch');
    final books = box.values.whereType<Map>().where(
      (book) => book['bytes'] is Uint8List,
    );
    expect(books, hasLength(20));
    expect(books.map((book) => book['sha256']).toSet(), hasLength(20));
    expect(find.textContaining('20 importado(s)'), findsOneWidget);
    expect(find.textContaining('20 duplicado(s)'), findsOneWidget);
  });

  testWidgets('retoma EPUB preparado após recriar a tela', (tester) async {
    final bytes = _epubBytes('Livro retomado');
    await Hive.openBox<dynamic>('epub_library_resume');
    final queue = await Hive.openBox<dynamic>('epub_import_queue_resume');
    await queue.put('pending-1', {
      'id': 'pending-1',
      'name': 'retomado.epub',
      'bytes': bytes,
      'queuedAt': DateTime.now().toIso8601String(),
    });

    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'resume')),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final library = Hive.box<dynamic>('epub_library_resume');
      for (var attempt = 0; attempt < 300; attempt++) {
        final found = library.values.whereType<Map>().any(
          (book) => book['title'] == 'Livro retomado',
        );
        if (found && queue.isEmpty) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();

    final library = Hive.box<dynamic>('epub_library_resume');
    final saved = library.values.whereType<Map>().where(
      (book) => book['title'] == 'Livro retomado',
    );
    expect(saved, hasLength(1));
    expect(queue, isEmpty);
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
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

  testWidgets('abre o leitor em tela integral e permite retornar à navegação', (
    tester,
  ) async {
    // A large deterministic viewport keeps the list item visible and avoids
    // scroll animations in this route-transition test.
    await tester.binding.setSurfaceSize(const Size(800, 1600));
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
            readerPageOverride: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('LEITOR DE TESTE'),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Fechar leitor'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('NAVEGAÇÃO GLOBAL'), findsOneWidget);
    final bookTile = find.ancestor(
      of: find.text('Livro em tela integral'),
      matching: find.byType(ListTile),
    );
    expect(bookTile, findsOneWidget);
    expect(
      tester.getRect(bookTile).bottom,
      lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio),
      reason: 'O item deve estar visível sem rolagem animada no teste.',
    );

    await tester.ensureVisible(find.text('Livro em tela integral'));
    await tester.tap(find.text('Livro em tela integral'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEITOR DE TESTE'), findsOneWidget);
    expect(find.text('NAVEGAÇÃO GLOBAL').hitTestable(), findsNothing);

    await tester.tap(find.text('Fechar leitor'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('NAVEGAÇÃO GLOBAL'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 45)));

  testWidgets('troca layout e filtra por leitura na biblioteca da conta', (
    tester,
  ) async {
    final box = Hive.box<dynamic>('epub_library_filtros');
    await tester.pumpWidget(
      const MaterialApp(home: EpubLibraryPage(accountId: 'filtros')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.text('Em andamento'), findsOneWidget);
    expect(find.text('Importar EPUBs'), findsOneWidget);
    expect(find.text('Paginômetro'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Lista'));
      await box.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(box.get('__layout'), 'list');
    expect(find.byType(SliverList), findsOneWidget);
    await tester.tap(find.text('Lendo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Livro para ler'), findsNothing);
    expect(find.text('Em andamento'), findsOneWidget);
  });
}
