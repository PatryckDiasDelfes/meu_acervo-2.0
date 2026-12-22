import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/epub/pages/epub_library_page.dart';
import 'package:meu_acervo/features/home/presentation/widgets/home_resume_reading.dart';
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
    final rootnavLibrary = await Hive.openBox<dynamic>('epub_library_rootnav');
    await rootnavLibrary.put('__layout', 'list');
    await rootnavLibrary.put('book-rootnav', {
      'id': 'book-rootnav',
      'title': 'Livro em tela integral',
      'name': 'Livro em tela integral.epub',
      'bytes': Uint8List(0),
      'sha256': 'hash-teste',
      'metadataLoaded': true,
      'progress': 0.0,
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

  testWidgets('retoma o EPUB indicado pela Home e volta à biblioteca', (
    tester,
  ) async {
    final box = Hive.box<dynamic>('epub_library_rootnav');
    await tester.runAsync(
      () => box.put('book-rootnav', {
        ...box.get('book-rootnav') as Map,
        'progress': .25,
        'positionChangedAt': '2026-12-21T10:00:00Z',
      }),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: HomeResumeReading(
              accountId: 'rootnav',
              open: (id) => context.go('/leitura?retomar=$id'),
            ),
          ),
        ),
        GoRoute(
          path: '/leitura',
          builder: (context, state) => EpubLibraryPage(
            accountId: 'rootnav',
            resumeId: state.uri.queryParameters['retomar'],
            readerPageOverride: Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(context, rootNavigator: true).pop(),
                  child: const Text('Fechar leitor retomado'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Livro em tela integral'), findsOneWidget);
    expect(find.textContaining('25% de progresso'), findsOneWidget);
    await tester.tap(find.text('Retomar EPUB'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fechar leitor retomado'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.toString(), '/leitura');
    expect(find.byType(EpubLibraryPage), findsOneWidget);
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

    await tester.ensureVisible(bookTile);
    expect(bookTile.hitTestable(), findsOneWidget);
    await tester.tap(bookTile);
    // Allow the async open operation and the MaterialPageRoute transition to
    // complete independently; a single fixed frame can race the route push.
    for (
      var frame = 0;
      frame < 20 && find.text('LEITOR DE TESTE').evaluate().isEmpty;
      frame++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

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
