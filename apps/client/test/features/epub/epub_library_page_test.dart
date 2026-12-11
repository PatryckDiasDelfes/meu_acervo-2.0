import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/presentation/pages/epub_library_page.dart';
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
    debugPrint('EPUB_NAV: before-hive-open');
    final library = await Hive.openBox<dynamic>('epub_library_rootnav');
    await library.put('__layout', 'list');
    await library.put('book-rootnav', {
      'id': 'book-rootnav',
      'title': 'Livro em tela integral',
      'name': 'Livro em tela integral.epub',
      'bytes': Uint8List(0),
      'metadataLoaded': true,
      'progress': 0.0,
    });

    // A large deterministic viewport keeps the list item visible and avoids
    // scroll animations in this route-transition test.
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    debugPrint('EPUB_NAV: surface-size');
    addTearDown(() => tester.binding.setSurfaceSize(null));
    debugPrint('EPUB_NAV: before-pumpWidget');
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
    debugPrint('EPUB_NAV: after-pumpWidget');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    debugPrint('EPUB_NAV: after-initial-pumps');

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

    debugPrint('EPUB_NAV: before-book-tap');
    await tester.tap(find.text('Livro em tela integral'));
    debugPrint('EPUB_NAV: after-book-tap');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    debugPrint('EPUB_NAV: after-reader-transition');

    expect(find.text('LEITOR DE TESTE'), findsOneWidget);
    expect(find.text('NAVEGAÇÃO GLOBAL'), findsNothing);

    debugPrint('EPUB_NAV: before-close-tap');
    await tester.tap(find.text('Fechar leitor'));
    debugPrint('EPUB_NAV: after-close-tap');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    debugPrint('EPUB_NAV: after-close-transition');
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
    expect(find.text('Importar EPUB'), findsOneWidget);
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
