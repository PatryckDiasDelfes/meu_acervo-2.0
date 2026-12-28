import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/testing.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/errors/app_failure.dart';
import 'package:meu_acervo/features/guest_library/data/sheet.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';
import 'package:uuid/uuid.dart';
import 'package:meu_acervo/features/catalog/domain/isbn.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/registration_edition.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/connected_registration_draft.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/account_inventory.dart'
    show AccountInventory;
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/collection/data/datasources/inventory_record_data_source.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/loans/data/datasources/organization_remote_datasource.dart';
import 'package:meu_acervo/features/loans/data/repositories/rest_organization_repository.dart';

typedef _Adapter = ({
  String source,
  String destination,
  Future<List<String>> Function(String) ids,
  Future<String> Function(String, String) condition,
  Future<void> Function(String, String, String) updateCondition,
  Future<void> Function(String) move,
  Future<void> Function(String) archive,
  Future<void> Function(String) restore,
  Future<void> Function() reopen,
  Future<Set<String>> Function(String) search,
  Future<void> Function(String) createShelf,
  Future<List<String>> Function() shelves,
  Future<void> Function(String) removeShelf,
  Future<void> Function(String, Inventory) saveInventory,
  Future<Inventory> Function(String) readInventory,
  Future<List<String>> Function(String) financialHistory,
  Future<void> Function(String title, String isbn, int quantity) register,
  Future<List<({String title, String isbn, String editionGroup})>> Function()
  registered,
  Future<void> Function(String id, String expected, String target) moveShelf,
  Future<String> Function(String id) location,
});

Future<_Adapter> _guest() async {
  var library = GuestLibrary.local();
  const source = 'snapshot';
  final destination = (await library.createCollection('Destino')).id;
  await library.save(
    title: 'Livro',
    author: 'Autora',
    location: '',
    quantity: 2,
  );
  return (
    register: (title, isbn, quantity) async {
      await library.save(
        title: title,
        author: 'Autora',
        location: '',
        isbn: isbn,
        quantity: quantity,
      );
    },
    registered: () async => [
      for (final copy in await library.load())
        (title: copy.title, isbn: copy.isbn, editionGroup: copy.groupingKey),
    ],
    financialHistory: (id) async =>
        (await library.load(collectionId: destination))
            .singleWhere((copy) => copy.id == id)
            .inventory
            .history,
    moveShelf: (id, expected, target) async {
      await library.moveMany(
        destination,
        destination,
        {id},
        target,
        expectedShelf: expected,
      );
    },
    location: (id) async =>
        (await library.load(collectionId: destination))
            .singleWhere((copy) => copy.id == id)
            .location,
    createShelf: (name) => library.customizeShelf(destination, null, name),
    shelves: () => library.shelves(destination),
    removeShelf: (name) => library.removeShelf(destination, name),
    saveInventory: (id, inventory) async {
      final copy = (await library.load(collectionId: destination))
          .firstWhere((copy) => copy.id == id);
      await library.save(
        collectionId: destination,
        id: id,
        title: copy.title,
        author: copy.author,
        location: copy.location,
        condition: copy.condition,
        inventory: inventory,
      );
    },
    readInventory: (id) async =>
        (await library.load(collectionId: destination))
            .firstWhere((copy) => copy.id == id)
            .inventory,
    source: source,
    destination: destination,
    ids: (collection) async =>
        (await library.load(collectionId: collection))
            .map((book) => book.id)
            .toList(),
    condition: (collection, id) async =>
        (await library.load(collectionId: collection))
            .firstWhere((book) => book.id == id)
            .condition,
    updateCondition: (collection, id, expected) async {
      await library.setCopyConditions(collection, {
        id: 'Bom',
      }, expected: expected);
    },
    move: (id) async =>
        library.moveMany(source, destination, {id}, 'Estante inexistente'),
    archive: (id) async => library.remove(id, collectionId: destination),
    restore: (id) => library.restore(destination, id),
    reopen: () async {
      await Hive.close();
      library = GuestLibrary.local();
    },
    search: (query) async {
      final list = BookListController(library);
      await list.load();
      list.filter = query;
      return {
        for (final group in list.visible)
          for (final copy in group) copy.id,
      };
    },
  );
}

final _liveUrl = Platform.environment['LIBRARY_CONTRACT_API_URL'];
final _liveToken = Platform.environment['LIBRARY_CONTRACT_ACCESS_TOKEN'];

AcervoApi _authenticatedApi(http.Client client) {
  final url = _liveUrl;
  if (url == null || _liveToken == null) {
    throw StateError('Execute o script de integração com o Supabase local.');
  }
  return AcervoApi(url, client, () => _liveToken);
}

Future<_Adapter> _account({bool authenticated = false}) async {
  http.Client client = authenticated
      ? http.Client()
      : MockClient((_) async => throw StateError('sem conexão'));
  OfflineLibrary? offline;
  AcervoApi open() => authenticated
      ? _authenticatedApi(client)
      : (offline = OfflineLibrary(
          AcervoApi('https://test.invalid', client, () => 'ficticio'),
          'contract',
          browseByTitle: true,
        )..pause());
  var db = open();
  Future<void> close() async {
    await offline?.shutdown();
    offline?.dispose();
    offline = null;
    client.close();
  }

  addTearDown(close);
  var repository = RestLibraryRepository(db);
  final source = const Uuid().v4();
  final destination = const Uuid().v4();
  await repository.createAcervo(source, 'Origem');
  await repository.createAcervo(destination, 'Destino');

  Future<void> register(String title, String isbn, int quantity) async {
    final id = const Uuid().v4();
    final edition = await resolveRegistrationEdition(
      db,
      GuestCopy(
        id: id,
        title: title,
        author: 'Autora',
        isbn: isbn,
        location: '',
      ),
      id,
    );
    await repository.registerCopies(
      source,
      const Uuid().v4(),
      edition.id,
      quantity,
    );
  }

  await register('Livro', '', 2);
  final device = const Uuid().v4();
  Future<void> archive(String id, bool archived) async {
    final local = offline;
    if (local != null) {
      await local.archive(id, archived);
      return;
    }
    final page = await db.request(
      'collection/acervos/$destination/copies',
      query: {'includeArchived': '1'},
    ) as Map;
    final row = (page['items'] as List).cast<Map>().singleWhere(
      (row) => row['id'] == id,
    );
    await db.request(
      'collection/acervos/$destination/copies/$id/revisions/${const Uuid().v4()}',
      body: {
        'device': device,
        'version': row['copyVersion'],
        'archived': archived,
        'tag': row['tag'] ?? '',
        'position': row['position'] ?? '',
      },
    );
  }

  return (
    register: register,
    registered: () async => [
      for (final copy in (await repository.copies(source, null, 0)).items)
        (
          title: copy.edition.title,
          isbn: copy.edition.isbn ?? '',
          editionGroup: copy.edition.id,
        ),
    ],
    financialHistory: (id) async {
      final row = await InventoryRecord(db, destination, id).load();
      return [
        for (final event in row['events'] as List)
          '${BookCurrency.fromCode(event['paidCurrency']).formatDatabaseValue(event['paid_value'])}'
              ' · ${BookCurrency.fromCode(event['valueCurrency']).formatDatabaseValue(event['avg_value'])}',
      ];
    },
    moveShelf: (id, expected, target) async {
      final organization = RestOrganizationRepository(
        OrganizationRemoteDataSource(db),
      );
      final shelves = await organization.loadShelves(destination);
      String shelfId(String name) =>
          shelves.singleWhere((shelf) => shelf.name == name).id;
      await organization.moveCopy(
        destination,
        id,
        shelfId(target),
        expected.isEmpty ? null : shelfId(expected),
      );
    },
    location: (id) async {
      final organization = RestOrganizationRepository(
        OrganizationRemoteDataSource(db),
      );
      return (await organization.loadCopyLocation(
            destination,
            id,
          )).shelf?.name ??
          '';
    },
    createShelf: (name) async {
      final organization = RestOrganizationRepository(
        OrganizationRemoteDataSource(db),
      );
      await organization.createShelf(destination, const Uuid().v4(), name);
    },
    removeShelf: (name) async {
      final organization = RestOrganizationRepository(
        OrganizationRemoteDataSource(db),
      );
      final shelf = (await organization.loadShelves(destination))
          .singleWhere((shelf) => shelf.name == name);
      await db.request(
        'collection/acervos/$destination/shelves/${shelf.id}/remove',
        body: {},
      );
    },
    shelves: () async {
      final organization = RestOrganizationRepository(
        OrganizationRemoteDataSource(db),
      );
      return (await organization.loadShelves(destination))
          .map((shelf) => shelf.name)
          .toList();
    },
    saveInventory: (id, inventory) async {
      final record = InventoryRecord(db, destination, id);
      final existing = await record.load();
      await record.save(inventory, existing['condition'] as String);
    },
    readInventory: (id) async =>
        Inventory.fromJson(await InventoryRecord(db, destination, id).load()),
    source: source,
    destination: destination,
    ids: (collection) async => (await repository.copies(
      collection,
      null,
      0,
    )).items.map((book) => book.id).toList(),
    condition: (collection, id) async {
      final row = await db.request(
        'collection/acervos/$collection/copies/$id/inventory',
      ) as Map;
      return row['condition'] as String;
    },
    updateCondition: (collection, id, expected) async {
      await db.request(
        'collection/acervos/$collection/batch-condition',
        body: {
          'operationId': const Uuid().v4(),
          'items': [
            {'id': id, 'condition': 'Bom', 'expectedCondition': expected},
          ],
        },
      );
    },
    move: (id) async {
      final controller = LibraryController(repository, accountId: 'contract')
        ..selected = Acervo(id: source, name: 'Origem');
      final inventory = AccountInventory(
        db,
        RestOrganizationRepository(OrganizationRemoteDataSource(db)),
        controller,
      );
      try {
        await inventory.load(true);
        await inventory.moveSelected(destination, {id}, 'Estante inexistente');
      } finally {
        controller.dispose();
      }
    },
    archive: (id) => archive(id, true),
    restore: (id) => archive(id, false),
    reopen: () async {
      await close();
      client = authenticated
          ? http.Client()
          : MockClient((_) async => throw StateError('sem conexão'));
      db = open();
      repository = RestLibraryRepository(db);
      await repository.acervos();
    },
    search: (query) async => (await repository.copies(
      source,
      null,
      0,
      query: query,
    )).items.map((copy) => copy.id).toSet(),
  );
}

void main() {
  test(
    'capa pendente sobrevive à reabertura e sai da fila ao sincronizar',
    () async {
      final directory = await Directory.systemTemp.createTemp();
      Hive.init(directory.path);
      addTearDown(() async {
        await Hive.close();
        await directory.delete(recursive: true);
      });
      const copy = '4aacfe07-f934-45c7-9e17-cc7d6129893f';
      final uploads = <Map<String, dynamic>>[];
      final serverVersion = List.filled(64, 'a').join();
      var removals = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/cover/remove')) {
          expect(jsonDecode(request.body)['expectedVersion'], serverVersion);
          removals++;
          return http.Response('{"saved":true,"version":"none"}', 200);
        }
        if (request.url.path.endsWith('/cover')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          uploads.add(body);
          if (body['expectedVersion'] != serverVersion) {
            return http.Response(
              jsonEncode({
                'message': 'Capa alterada',
                'current': {'coverVersion': serverVersion},
              }),
              409,
              headers: {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('{"saved":true}', 200);
      });
      addTearDown(client.close);
      final api = AcervoApi('https://test.invalid', client, () => 'ficticio');
      final file = File('${directory.path}/account.sqlite');
      final key = await AesGcm.with256bits().newSecretKey();
      final seed = LibraryVault(NativeDatabase(file), key);
      await seed.write({
        for (final group in LibraryVault.groups) group: [],
        'queue': [],
      });
      await seed.close();
      OfflineLibrary open() => OfflineLibrary(
        api,
        'cover-contract',
        background: true,
        vaultFactory: () async => LibraryVault(NativeDatabase(file), key),
      )..pause();
      var db = open();
      addTearDown(() => db.shutdown());
      await db.request('collection/copies/$copy/cover', body: {'data': 'BAUG'});
      await db.request('collection/copies/$copy/cover', body: {'data': 'AQID'});
      expect(db.pending, 1);
      expect(uploads, isEmpty);
      expect(await db.pendingCopyCover(copy), [1, 2, 3]);
      await db.shutdown();
      db.dispose();
      db = open();
      expect(await db.pendingCopyCover(copy), [1, 2, 3]);
      db.resume();
      await db.sync();
      expect(db.hasCoverConflict, isTrue);
      expect(await db.pendingCopyCover(copy), [1, 2, 3]);
      await db.resolveCoverConflict(keepLocal: true);
      expect(uploads, [
        {'data': 'AQID', 'expectedVersion': 'unknown'},
        {'data': 'AQID', 'expectedVersion': serverVersion},
      ]);
      expect(await db.pendingCopyCover(copy), isNull);
      expect(db.pending, 0);
      expect(await db.readCover('copy:$copy'), [1, 2, 3]);

      await db.request('collection/copies/$copy/cover', body: {'data': 'BAUG'});
      await db.sync();
      expect(db.hasCoverConflict, isTrue);
      await db.resolveCoverConflict(keepLocal: false);
      expect(db.pending, 0);
      expect(await db.readCover('copy:$copy'), [1, 2, 3]);

      await db.request(
        'collection/copies/$copy/cover/remove',
        body: {'expectedVersion': serverVersion},
      );
      expect(await db.pendingCopyCoverRemoval(copy), isTrue);
      await db.sync();
      expect(removals, 1);
      expect(db.pending, 0);
      expect(await db.readCover('copy:$copy'), isNull);
    },
  );

  for (final guest in [true, false]) {
    test(
      'recupera backup antigo sem campos novos — ${guest ? "visitante" : "conta"}',
      () async {
        final directory = await Directory.systemTemp.createTemp();
        Hive.init(directory.path);
        addTearDown(() async {
          await Hive.close();
          await directory.delete(recursive: true);
        });
        const id = 'exemplar-legado';
        const title = 'Livro legado';
        const inventory = {'paid': 1750, 'value': 2800};
        if (guest) {
          final oldBackup = jsonEncode({
            'format': 'meu-acervo-visitante',
            'version': 1,
            'copies': [
              {
                'id': id,
                'title': title,
                'author': 'Autora',
                'location': '',
                'inventory': inventory,
              },
            ],
          });
          final books = parseSheet((
            'legado.json',
            Uint8List.fromList(utf8.encode(oldBackup)),
          ));
          final library = GuestLibrary.local();
          expect(await library.importBooks('snapshot', books), 1);
          expect(await library.importBooks('snapshot', books), 0);
          await Hive.close();
          final recovered = (await GuestLibrary.local().load()).single;
          expect((recovered.id, recovered.title), (id, title));
          expect(
            (recovered.inventory.paid, recovered.inventory.value),
            (1750, 2800),
          );
          expect(
            (
              recovered.inventory.paidCurrency,
              recovered.inventory.valueCurrency,
            ),
            (BookCurrency.brl, BookCurrency.brl),
          );
          expect(recovered.inventory.history, isEmpty);
          return;
        }

        const owner = 'legacy-contract';
        const acervo = 'legacy';
        const edition = {
          'id': 'edicao',
          'workId': 'obra',
          'title': title,
          'category': 'book',
          'label': 'Edição',
        };
        final box = await Hive.openBox<String>('library_v1_$owner');
        await box.put(
          'state',
          jsonEncode({
            'collections': [
              {'id': acervo, 'name': 'Meu Acervo'},
            ],
            'copies': [
              {
                'id': id,
                'collection': acervo,
                'edition': edition,
                'ordinal': 1,
                'quantity': 1,
                'inventory': inventory,
              },
            ],
            'editions': [edition],
            'queue': [
              {
                'path': 'collection/acervos/$acervo',
                'body': {'name': 'Meu Acervo'},
              },
            ],
          }),
        );
        final file = File('${directory.path}/legacy.sqlite');
        final key = await AesGcm.with256bits().newSecretKey();
        final client = MockClient((_) async => throw StateError('sem conexão'));
        addTearDown(client.close);
        final api = AcervoApi('https://test.invalid', client, () => 'ficticio');
        OfflineLibrary open() => OfflineLibrary(
          api,
          owner,
          vaultFactory: () async => LibraryVault(NativeDatabase(file), key),
        )..pause();
        var db = open();
        addTearDown(() => db.shutdown());
        await db.open();
        expect(box.get('state'), isNull);
        await db.shutdown();
        db.dispose();
        db = open();
        final recovered = (await RestLibraryRepository(
          db,
        ).copies(acervo, null, 0)).items.single;
        expect((recovered.id, recovered.edition.title), (id, title));
        final values = Inventory.fromJson(
          await InventoryRecord(db, acervo, id).load(),
        );
        expect((values.paid, values.value), (1750, 2800));
        expect(
          (values.paidCurrency, values.valueCurrency),
          (BookCurrency.brl, BookCurrency.brl),
        );
        expect(values.history, isEmpty);
        expect(db.pending, 1);
      },
    );
  }

  if (_liveUrl != null) {
    test('cadastro grava capas por exemplar e retoma envio parcial na API autenticada', () async {
      final client = http.Client();
      addTearDown(client.close);
      var uploads = 0;
      final interrupted = MockClient((request) async {
        if (request.method == 'PUT' &&
            request.url.path.startsWith('/collection/copies/') &&
            request.url.path.endsWith('/cover') &&
            ++uploads == 2) {
          return http.Response(
            '{"code":"database_unavailable"}',
            503,
            headers: {'content-type': 'application/json'},
          );
        }
        final outgoing = http.Request(request.method, request.url)
          ..headers.addAll(request.headers)
          ..bodyBytes = request.bodyBytes;
        return http.Response.fromStream(await client.send(outgoing));
      });
      addTearDown(interrupted.close);
      final api = _authenticatedApi(client);
      final repository = RestLibraryRepository(api);
      final acervo = const Uuid().v4(), seed = const Uuid().v4();
      const book = GuestCopy(
        id: 'cadastro',
        title: 'Livro com capa manual',
        publisher: 'Editora de homologação',
        author: 'Autora',
        isbn: '9780140328721',
        location: '',
      );
      await repository.createAcervo(acervo, 'Capas no cadastro');
      final edition = await resolveRegistrationEdition(api, book, seed);
      expect(edition.publisher, book.publisher);
      await repository.registerCopies(acervo, const Uuid().v4(), edition.id, 1);
      final original = (await repository.copies(
        acervo,
        null,
        0,
      )).items.single.id;
      const previousImage =
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGO4Gq8CRAwQCgAocgVhAwKMJQAAAABJRU5ErkJggg==';
      final cover = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGMQiLkPRAwQCgAhBgUtKNYqrAAAAABJRU5ErkJggg==',
      );
      final editionPath = 'catalog/editions/${edition.id}/cover';
      await api.request(editionPath, body: {'data': previousImage});
      final editionCover = await api.request(editionPath, bytes: true);

      final directory = await Directory.systemTemp.createTemp();
      Hive.init(directory.path);
      addTearDown(() async {
        await Hive.close();
        await directory.delete(recursive: true);
      });
      final store = GuestLibrary.accountDrafts('registro');
      final draft = await ConnectedRegistrationDraft.prepare(store, acervo, (
        book: book,
        cover: cover,
        quantity: 2,
        destination: acervo,
      ));
      final registration = draft.registration(
        _authenticatedApi(interrupted),
        store,
      );
      expect(await registration.submit(), 1);
      expect(registration.registered, isTrue);
      Future<List<(String, String?)>> registeredCopies() async => [
        for (final copy in (await repository.copies(acervo, null, 0)).items)
          if (copy.id != original) (copy.id, copy.edition.publisher),
      ];
      Future<Object?> personalCover(String id) => api.request(
        'collection/copies/$id/cover',
        bytes: true,
        acceptMissing: true,
      );
      final registered = await registeredCopies();
      expect(registered.map((copy) => copy.$2), everyElement(book.publisher));
      final copies = registered.map((copy) => copy.$1).toList();
      expect(copies.toSet(), hasLength(2));
      final firstCovers = await Future.wait(copies.map(personalCover));
      final savedIndex = firstCovers.indexWhere((image) => image != null);
      expect(firstCovers.whereType<Uint8List>(), hasLength(1));

      final savedId = copies[savedIndex];
      final path = 'collection/copies/$savedId/cover';
      final current = await api.request('$path/version') as Map;
      await api.request(
        path,
        body: {'data': previousImage, 'expectedVersion': current['version']},
      );
      final newerImage = await personalCover(savedId);

      await Hive.close();
      final reopened = GuestLibrary.accountDrafts('registro');
      expect(
        await ConnectedRegistrationDraft.load(
          GuestLibrary.accountDrafts('outra-conta'),
        ),
        isNull,
      );
      final restored = (await ConnectedRegistrationDraft.load(reopened))!;
      expect(restored.operation, draft.operation);
      expect(restored.details.cover, cover);
      expect(restored.editionId, edition.id);
      final retry = restored.registration(
        _authenticatedApi(interrupted),
        reopened,
      );
      expect(await retry.submit(), 0);
      await restored.clear(reopened);
      expect(await ConnectedRegistrationDraft.load(reopened), isNull);
      expect(await registeredCopies(), unorderedEquals(registered));
      expect(await personalCover(savedId), newerImage);
      expect(
        await personalCover(copies[1 - savedIndex]),
        firstCovers[savedIndex],
      );
      expect(await personalCover(original), isNull);
      expect(await api.request(editionPath, bytes: true), editionCover);
    });

    test('recupera backup antigo sem campos novos — API autenticada', () async {
      final client = http.Client();
      addTearDown(client.close);
      final api = _authenticatedApi(client);
      final repository = RestLibraryRepository(api);
      final acervo = const Uuid().v4(),
          source = const Uuid().v4(),
          operation = const Uuid().v4();
      const title = 'Livro legado';
      await repository.createAcervo(acervo, 'Acervo legado');
      final edition = await resolveRegistrationEdition(
        api,
        GuestCopy(id: source, title: title, author: 'Autora', location: ''),
        operation,
      );
      final backup = {
        'version': 1,
        'items': [
          {
            'id': source,
            'editionId': edition.id,
            'inventory': {'paid': 1750, 'value': 2800},
          },
        ],
      };
      final path = 'collection/acervos/$acervo/transfer/merge';
      final merged = await api.request(path, body: backup) as Map;
      final repeated = await api.request(path, body: backup) as Map;
      expect(merged['newItems'], 1);
      expect(repeated['newItems'], 0);
      expect(repeated['copyIds'], merged['copyIds']);
      final recovered = (await repository.copies(acervo, null, 0)).items.single;
      expect(recovered.id, (merged['copyIds'] as Map)[source]);
      expect(recovered.edition.title, title);
      final values = Inventory.fromJson(
        await InventoryRecord(api, acervo, recovered.id).load(),
      );
      expect((values.paid, values.value), (1750, 2800));
      expect(
        (values.paidCurrency, values.valueCurrency),
        (BookCurrency.brl, BookCurrency.brl),
      );
      expect(values.history, isEmpty);
    });
  }

  for (final entry in {
    'visitante': _guest,
    'conta offline': _account,
    if (_liveUrl != null)
      'API autenticada': () => _account(authenticated: true),
  }.entries) {
    test(
      'cadastro, estantes, histórico e ciclo do exemplar — ${entry.key}',
      () async {
        final directory = await Directory.systemTemp.createTemp();
        Hive.init(directory.path);
        addTearDown(() async {
          await Hive.close();
          await directory.delete(recursive: true);
        });
        final adapter = await entry.value();
        await adapter.register('Cadastro manual', '', 1);
        await adapter.register('Cadastro por ISBN', '0306406152', 1);
        await adapter.register('Cadastro por ISBN', '9780306406157', 1);
        await adapter.reopen();
        final registered = await adapter.registered();
        expect(
          registered
              .where((copy) => copy.title == 'Cadastro manual')
              .single
              .isbn,
          isEmpty,
        );
        final byIsbn = registered.where(
          (copy) => copy.title == 'Cadastro por ISBN',
        );
        expect(byIsbn, hasLength(2));
        expect(byIsbn.map((copy) => isbn13(copy.isbn)).toSet(), {
          '9780306406157',
        });
        expect(byIsbn.map((copy) => copy.editionGroup).toSet(), hasLength(1));
        final newIds = await adapter.ids(adapter.source);
        expect(newIds.toSet(), hasLength(5));
        final ids = (await adapter.search('livro')).toList();
        expect(ids.toSet(), hasLength(2));
        expect(await adapter.search('  aUtOrA  '), newIds.toSet());
        expect(await adapter.search('termo ausente'), isEmpty);
        final conflict = throwsA(
          anyOf(isA<StateError>(), isA<LibraryFailure>()),
        );
        final first = ids.first;
        final second = ids.last;
        await adapter.updateCondition(adapter.source, first, '');
        await expectLater(
          adapter.updateCondition(adapter.source, first, ''),
          conflict,
        );
        expect(await adapter.condition(adapter.source, first), 'Bom');

        await adapter.move(first);
        await expectLater(adapter.move(first), conflict);
        expect(await adapter.search('livro'), {second});
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.location(first), isEmpty);
        expect(await adapter.condition(adapter.destination, first), 'Bom');

        await adapter.archive(first);
        expect(await adapter.ids(adapter.destination), isEmpty);
        await adapter.restore(first);
        await adapter.createShelf('Estante principal');
        await adapter.createShelf('Estante secundária');
        await adapter.moveShelf(first, '', 'Estante principal');
        await adapter.moveShelf(
          first,
          'Estante principal',
          'Estante secundária',
        );
        await expectLater(
          adapter.moveShelf(first, '', 'Estante principal'),
          throwsA(anyOf(isA<StateError>(), isA<ConflictFailure>())),
        );
        await adapter.saveInventory(
          first,
          const Inventory(
            paid: 1800,
            value: 2000,
            valueCurrency: BookCurrency.usd,
          ),
        );
        final previous = await adapter.readInventory(first);
        await adapter.saveInventory(
          first,
          Inventory(
            history: previous.history,
            paid: 2500,
            value: 3100,
            valueCurrency: BookCurrency.usd,
          ),
        );
        await adapter.reopen();
        expect(
          await adapter.shelves(),
          unorderedEquals(['Estante principal', 'Estante secundária']),
        );
        expect(await adapter.location(first), 'Estante secundária');
        final history = await adapter.financialHistory(first);
        for (final (paid, value) in [(1800, 2000), (2500, 3100)]) {
          expect(
            history,
            contains(
              allOf(
                contains(BookCurrency.brl.format(paid)),
                contains(BookCurrency.usd.format(value)),
              ),
            ),
          );
        }
        final inventory = await adapter.readInventory(first);
        expect(inventory.paid, 2500);
        expect(inventory.paidCurrency, BookCurrency.brl);
        expect(inventory.value, 3100);
        expect(inventory.valueCurrency, BookCurrency.usd);
        await adapter.removeShelf('Estante principal');
        await adapter.removeShelf('Estante secundária');
        await adapter.reopen();
        expect(await adapter.shelves(), isEmpty);
        expect(await adapter.location(first), isEmpty);
        expect(await adapter.search('livro'), {second});
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.condition(adapter.destination, first), 'Bom');
      },
    );
  }
}
