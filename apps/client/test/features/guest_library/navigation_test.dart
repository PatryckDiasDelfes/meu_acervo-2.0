import 'dart:convert';
import 'dart:typed_data';

import 'package:meu_acervo/core/router/app_router.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:meu_acervo/shared/widgets/shelf_selector.dart';

void main() {
  testWidgets('navegação mantém rótulos acessíveis com fonte ampliada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final box = await Hive.openBox<String>('nav-scale', bytes: Uint8List(0));
    addTearDown(box.close);
    final router = createOfflineRouter(GuestLibrary(() async => box));
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
      ),
    );
    await tester.pumpAndSettle();
    router.go('/acervo');
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Acervo')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Configurações')), findsWidgets);
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('voltar da Home preserva busca do acervo sem reler a caixa', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await SharedPreferencesAsync().clear();
    final box = await Hive.openBox<String>('tabs', bytes: Uint8List(0));
    addTearDown(box.close);
    var opens = 0;
    final library = GuestLibrary(() async {
      opens++;
      return box;
    });
    await library.save(title: 'Livro', author: 'A', location: '');
    final router = createOfflineRouter(library);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    router.go('/acervo');
    await tester.pumpAndSettle();
    // Hive and the local preference adapter complete asynchronously; wait for
    // the initial snapshot to be rendered before interacting with search.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    final searchField = find.byKey(const ValueKey('library-search-field'));
    expect(searchField, findsOneWidget);
    await tester.enterText(searchField, 'livro');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('Livro'), findsOneWidget);
    final before = opens;
    final navigationBar = find.byType(NavigationBar);
    for (var i = 0; i < 3; i++) {
      final homeTab = find.descendant(
        of: navigationBar,
        matching: find.text('Home'),
      );
      await tester.ensureVisible(homeTab);
      await tester.pumpAndSettle();
      await tester.tap(homeTab);
      await tester.pumpAndSettle();
      expect(find.text('Meu Acervo'), findsOneWidget);

      final libraryTab = find.descendant(
        of: navigationBar,
        matching: find.text('Acervo'),
      );
      await tester.ensureVisible(libraryTab);
      await tester.pumpAndSettle();
      await tester.tap(libraryTab);
      await tester.pumpAndSettle();
      expect(find.text('livro'), findsOneWidget);
      expect(find.text('Livro'), findsOneWidget);
    }
    expect(opens, before);
  });

  test('prepara índice de busca em isolate para acervos grandes', () async {
    final box = await Hive.openBox<String>(
      'large-search-index',
      bytes: Uint8List(0),
    );
    addTearDown(box.close);
    final rows = [
      for (var i = 0; i < 1200; i++)
        GuestCopy(
          id: 'copy-$i',
          title: 'Livro ${i.toString().padLeft(4, '0')}',
          author: 'Autor $i',
          location: i.isEven ? 'Estante A' : 'Estante B',
        ).toJson(),
    ];
    await box.put(
      'snapshot',
      jsonEncode({
        'format': 'meu-acervo-visitante',
        'version': 1,
        'copies': rows,
      }),
    );

    final controller = BookListController(GuestLibrary(() async => box));
    await controller.load();
    controller.filter = 'LIVRO 1199';

    expect(controller.visible.single.single.title, 'Livro 1199');
  });
  test('reutiliza grupos e invalida a busca e a ordenação', () {
    final c = BookListController(
      GuestLibrary(() async => throw UnimplementedError()),
    );
    c.copies = const [
      GuestCopy(id: '1', title: 'Beta', author: 'B', location: 'A'),
      GuestCopy(id: '2', title: 'Alfa', author: 'A', location: ''),
    ];
    final initial = c.visible;
    expect(initial.first.first.id, '2');
    c.grid = true;
    expect(identical(c.visible, initial), true);
    c.descending = true;
    expect(c.visible.first.first.id, '1');
    c.shelf = '';
    expect(c.visible.single.first.id, '2');
    c.filter = 'beta';
    expect(c.visible, isEmpty);
    c.shelf = null;
    expect(c.visible.single.first.id, '1');
    c.copies = [];
    expect(c.visible, isEmpty);
  });
  for (final grid in [false, true]) {
    testWidgets('constrói somente capas próximas da tela, grade $grid', (
      tester,
    ) async {
      final built = <int>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LibraryView(
              header: const [],
              grid: grid,
              count: 20000,
              title: (i) => 'Livro $i',
              subtitle: (_) => 'Sem estante',
              cover: (i, w) {
                built.add(i);
                return SizedBox(width: w, height: 40);
              },
              open: (_) => null,
            ),
          ),
        ),
      );
      expect(built.length, inInclusiveRange(1, 80));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
      await tester.pumpAndSettle();
      expect(built.length, lessThan(200));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'cadastro seleciona estante existente e reinicia ao mudar de acervo',
    (tester) async {
      final box = await Hive.openBox<String>('pick', bytes: Uint8List(0));
      addTearDown(box.close);
      final lib = GuestLibrary(() async => box);
      await lib.customizeShelf('snapshot', null, 'Sala');
      final other = await lib.createCollection('Outra biblioteca');
      await lib.setPreference('draft:${other.id}', 'rascunho do destino');
      await tester.pumpWidget(
        MaterialApp(home: GuestLibraryPage(library: lib)),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Adicionar primeiro livro'));
      await tester.enterText(find.byType(TextFormField).at(1), 'Aurora');
      final picker = find.byType(ShelfSelector);
      expect(tester.widget<ShelfSelector>(picker).value, '');
      await tap(picker);
      await tap(find.text('Sala').last);
      expect(tester.widget<ShelfSelector>(picker).value, 'Sala');
      await tap(find.byType(DropdownButtonFormField<String>).first);
      await tap(find.text('Outra biblioteca').last);
      expect(tester.widget<ShelfSelector>(picker).value, '');
      expect(tester.widget<ShelfSelector>(picker).options, isEmpty);
      await tap(find.text('Salvar livro'));
      expect((await lib.load(collectionId: other.id)).single.location, '');
      expect(await lib.preference('draft:snapshot'), '');
      expect(await lib.preference('draft:${other.id}'), 'rascunho do destino');
    },
  );
}
