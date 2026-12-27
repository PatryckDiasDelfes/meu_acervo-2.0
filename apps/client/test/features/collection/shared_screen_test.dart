import 'package:meu_acervo/features/collection/presentation/pages/edition_details_page.dart';
import 'package:meu_acervo/features/guest_library/presentation/pages/book_details_page.dart';
import 'package:meu_acervo/shared/widgets/book_details_screen.dart';

import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';
import 'package:mockito/mockito.dart' show when;

import 'dart:io';

import 'package:flutter/services.dart';

import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/auth/presentation/controllers/session_controller.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/domain/workspace_catalog.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart' hide Row;
import 'package:provider/provider.dart';
import 'package:meu_acervo/features/collection/data/local/copy_pages.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/data/local/display_preferences.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';
import 'package:meu_acervo/features/collection/presentation/pages/workspace_page.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/guest_library_page.dart';
import 'package:meu_acervo/shared/widgets/library_screen.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

import '../../presentation/controllers/library_controller_test.mocks.dart';

class _WorkspaceApi extends Fake implements AcervoApi {
  final paths = <String>[];

  @override
  Future<Object?> request(
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    bool text = false,
    bool bytes = false,
    bool acceptMissing = false,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    paths.add(path);
    if (path == 'catalog/covers/settings') return {'maxBytes': 2000000};
    if (path.endsWith('/transfer/preview') ||
        path.endsWith('/transfer/merge')) {
      expect(body, {'version': 1, 'items': []});
      return {'newItems': 1, 'existingItems': 0};
    }
    return null;
  }
}

class _OfflineStore extends OfflineLibrary {
  _OfflineStore(AcervoApi remote) : super(remote, 'test', browseByTitle: true);

  bool rejected = false;
  int cancelledMoves = 0;

  @override
  bool get canCancelMove => rejected;

  @override
  Future<void> sync() async {}

  @override
  Future<void> cancelRejectedMove() async {
    cancelledMoves++;
    rejected = false;
  }

  @override
  Future<({Acervo collection, List<Copy> items})?> firstRemotePage() async =>
      null;
}

class _NoContributions extends Fake implements ContributionsRepository {}

class _NoSession extends Fake implements SessionController {
  @override
  String? get account => 'conta@example.test';
  @override
  bool get isPremiumAdmin => false;

  @override
  void addListener(void Function() listener) {}

  @override
  void removeListener(void Function() listener) {}
}

class _NoWorkspaceCatalog implements WorkspaceCatalog {
  @override
  Future<ExternalEdition?> lookup(String isbn) async => null;

  @override
  Future<void> requestPublication(Edition edition) async {}
}

class _NoCover implements CoverRepository {
  @override
  Future<Uint8List?> load(String editionId) async => null;
}

void main() {
  testWidgets('detalhes compartilham layout e menu aponta ao exemplar certo', (
    tester,
  ) async {
    final guest = GuestLibrary(() async => throw StateError('offline'));
    final preview = CoverPreviewsController(_NoCover());
    addTearDown(preview.dispose);
    const edition = Edition(
      id: 'edition',
      title: 'Edição de teste',
      workId: 'work',
      category: Category.book,
      label: 'Primeira',
      isPrivate: true,
    );
    final api = _WorkspaceApi();
    Offset? firstPosition;

    for (final connected in [false, true]) {
      Object? result;
      final page = connected
          ? MultiProvider(
              providers: [
                Provider<AcervoApi>.value(value: api),
                ChangeNotifierProvider.value(value: preview),
              ],
              child: EditionDetailsPage([
                for (var i = 1; i <= 2; i++)
                  Copy(
                    id: '$i',
                    ordinal: i,
                    quantity: 2,
                    edition: edition,
                    shelf: 'Sala',
                  ),
              ], accountId: 'test'),
            )
          : BookDetailsPage(guest, [
              for (var i = 1; i <= 2; i++)
                GuestCopy(
                  id: '$i',
                  title: edition.title,
                  author: '',
                  location: 'Sala',
                ),
            ]);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(connected),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.push<Object>(
                    context,
                    MaterialPageRoute(builder: (_) => page),
                  );
                },
                child: const Text('Abrir detalhes'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tap('Abrir detalhes');
      expect(find.byType(BookDetailsScreen), findsOneWidget);
      final action = find.widgetWithText(FilledButton, 'Editar livro');
      expect(action, findsOneWidget);
      final position = tester.getTopLeft(action);
      firstPosition ??= position;
      expect(position, firstPosition);
      expect(find.text('Adicionar exemplar'), findsNothing);
      await tap('Editar livro');
      if (connected) {
        expect((result as EditionChoice).copy.id, '1');
        expect((result as EditionChoice).action, EditionAction.edit);
      } else {
        expect((result as CopyChoice).copy.id, '1');
        expect((result as CopyChoice).action, CopyAction.edit);
      }

      await tap('Abrir detalhes');
      final menu = find.byTooltip('Ações do exemplar 2');
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('Adicionar exemplar'), findsOneWidget);
      await tap('Editar exemplar');
      if (connected) {
        expect((result as EditionChoice).copy.id, '2');
      } else {
        expect((result as CopyChoice).copy.id, '2');
      }
    }
    expect(tester.takeException(), isNull);
  });

  for (final populated in [false, true]) {
    testWidgets(
      'visitante e conta usam a mesma tela, ações e posições (com livros: $populated)',
      (tester) async {
        final box = await Hive.openBox<String>('screen', bytes: Uint8List(0));
        addTearDown(box.close);
        final guest = GuestLibrary(() async => box);
        if (populated) {
          await guest.save(title: 'Aurora', author: 'Ana', location: '');
        }
        const selected = Acervo(id: 'account', name: 'Meu Acervo');
        final repo = MockLibraryRepository();
        when(repo.search('', null, 0))
            .thenAnswer((_) async => const LibraryPage<Edition>(items: []));
        final c = LibraryController(repo, accountId: 'test')
          ..selected = selected
          ..acervos = [selected]
          ..collection = LibraryPage(
            items: [
              if (populated)
                const Copy(
                  id: 'copy',
                  ordinal: 1,
                  quantity: 1,
                  edition: Edition(
                    id: 'edition',
                    title: 'Aurora',
                    author: 'Ana',
                    category: Category.book,
                    label: '1',
                    workId: 'work',
                  ),
                ),
            ],
          );
        addTearDown(c.dispose);
        final positions = <String, Offset>{};
        final workspaceApi = _WorkspaceApi();
        final store = _OfflineStore(workspaceApi);
        addTearDown(store.dispose);
        for (final screen in <Widget>[
          GuestLibraryPage(library: guest),
          MultiProvider(
            providers: [
              Provider<AcervoApi>.value(value: workspaceApi),
              ChangeNotifierProvider<OfflineLibrary>.value(value: store),
              Provider<ContributionsRepository>.value(
                value: _NoContributions(),
              ),
              ChangeNotifierProvider<SessionController>.value(
                value: _NoSession(),
              ),
              Provider<WorkspaceCatalog>.value(value: _NoWorkspaceCatalog()),
              ChangeNotifierProvider(
                create: (_) => CoverPreviewsController(_NoCover()),
              ),
              Provider<LibraryDisplayController>(
                create: (_) =>
                    LibraryDisplayController(DisplayPreferences('test')),
              ),
              ChangeNotifierProvider.value(value: c),
            ],
            child: const WorkspacePage(),
          ),
        ]) {
          await tester.pumpWidget(MaterialApp(home: screen));
          await tester.pumpAndSettle();
          expect(find.byType(LibraryScreen), findsOneWidget);
          expect(find.byType(LibraryHeader), findsOneWidget);
          if (screen is! GuestLibraryPage) {
            final before = tester.widget<LibraryScreen>(
              find.byType(LibraryScreen),
            );
            await c.search();
            await tester.pumpAndSettle();
            expect(c.catalog, isNotNull);
            expect(
              tester.widget<LibraryScreen>(find.byType(LibraryScreen)),
              same(before),
              reason: 'Busca do catálogo não deve reconstruir o acervo.',
            );
          }
          for (final label in [
            'Meu Acervo',
            'Lote',
            'Organizar',
            'Resumo',
            if (populated) ...[
              'Buscar no meu acervo',
              'Status de leitura',
              'Favoritos',
              'Estantes',
              'Título A–Z',
              'Aurora',
              'Adicionar livro',
            ] else ...[
              'Seu acervo está vazio.',
              'Adicionar primeiro livro',
            ],
          ]) {
            final finder = find.text(label);
            expect(finder, findsOneWidget);
            final point = tester.getCenter(finder);
            expect(
              point,
              positions.putIfAbsent(label, () => point),
              reason: label,
            );
          }
          if (populated && screen is! GuestLibraryPage) {
            when(repo.copies('account', null, 0, editionId: 'edition'))
                .thenAnswer((_) async => c.collection!);
            await tester.tap(find.text('Aurora'));
            await tester.pumpAndSettle();
            await tester.tap(find.byTooltip('Ações do exemplar 1'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Alterar capa da edição'));
            await tester.pumpAndSettle();
            expect(
              workspaceApi.paths,
              containsAllInOrder([
                'catalog/covers/settings',
                'catalog/editions/edition/cover',
              ]),
            );
            expect(find.text('Capa privada da edição'), findsOneWidget);
            await tester.tap(find.text('Fechar'));
            await tester.pumpAndSettle();

            final directory = Directory.systemTemp.createTempSync(
              'acervo-transfer',
            );
            addTearDown(() => directory.delete(recursive: true));
            final file = File('${directory.path}/acervo.json')
              ..writeAsStringSync('{"version":1,"items":[]}');
            const selector = MethodChannel('plugins.flutter.io/file_selector');
            final messenger = tester.binding.defaultBinaryMessenger;
            messenger.setMockMethodCallHandler(
              selector,
              (_) async => [file.path],
            );
            addTearDown(
              () => messenger.setMockMethodCallHandler(selector, null),
            );
            final collectionBefore = c.collection!;
            when(repo.copies('account', null, 0))
                .thenAnswer((_) async => collectionBefore);

            await tester.tap(find.byTooltip('Configurações'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Importar e exportar'));
            await tester.pumpAndSettle();
            await tester.runAsync(() async {
              await tester.tap(find.text('Selecionar JSON'));
              for (
                var i = 0;
                i < 40 && find.text('Confirmar mesclagem').evaluate().isEmpty;
                i++
              ) {
                await Future<void>.delayed(const Duration(milliseconds: 15));
                await tester.pump(const Duration(milliseconds: 16));
              }
            });
            await tester.pumpAndSettle();
            await tester.tap(find.text('Confirmar mesclagem'));
            await tester.pumpAndSettle();
            expect(
              workspaceApi.paths,
              containsAllInOrder([
                'collection/acervos/account/transfer/preview',
                'collection/acervos/account/transfer/merge',
              ]),
            );
            await tester.tap(find.text('Fechar'));
            await tester.pumpAndSettle();

            store.rejected = true;
            await tester.tap(find.byTooltip('Status da sincronização'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Sincronizar agora'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Cancelar alteração'));
            await tester.pumpAndSettle();
            expect(store.cancelledMoves, 1);
          }
        }
      },
    );
  }
  test(
    'ordem e estante valem antes da paginação e respeitam o acervo',
    () async {
      final rows = <Row>[
        for (int i = 0; i < 120; i++)
          {
            'collection': 'a',
            'id': '$i',
            'edition': {
              'title': 'Livro ${(119 - i).toString().padLeft(3, "0")}',
            },
            'shelf': i.isEven ? 'Sala' : null,
          },
      ];
      final browse = LibraryBrowse();
      expect((await browse.read(rows, 'a', 0, 50)).first['id'], '119');
      browse.selectShelf('Sala');
      expect((await browse.read(rows, 'a', 50, 50)).length, 10);
      browse.reverse();
      expect((await browse.read(rows, 'a', 0, 50)).first['id'], '0');
      browse.selectShelf('');
      expect((await browse.read(rows, 'a', 0, 50)).first['id'], '1');
      expect(await browse.read(rows, 'b', 0, 50), isEmpty);
      expect(browse.shelf, isNull);
    },
  );
}
