import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/testing.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/book_list_controller.dart';
import 'package:uuid/uuid.dart';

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
    move: (id) async => library.moveMany(source, destination, {id}, ''),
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

Future<_Adapter> _account() async {
  final client = MockClient((_) async => throw StateError('sem conexão'));
  addTearDown(client.close);
  final api = AcervoApi('https://test.invalid', client, () => 'ficticio');
  OfflineLibrary open() =>
      OfflineLibrary(api, 'contract', browseByTitle: true)..pause();
  var db = open();
  addTearDown(() async {
    await db.shutdown();
    db.dispose();
  });
  var repository = RestLibraryRepository(db);
  const source = 'origem';
  const destination = 'destino';
  await repository.acervos();
  await repository.createAcervo(source, 'Origem');
  await repository.createAcervo(destination, 'Destino');
  await db.request(
    'catalog/contributions/obra',
    body: {
      'editionId': 'edicao',
      'title': 'Livro',
      'author': 'Autora',
      'category': 'book',
      'label': 'Primeira',
    },
  );
  await repository.registerCopies(source, 'registro', 'edicao', 2);
  return (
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
    move: (id) => repository.move(source, id, destination),
    archive: (id) => db.archive(id, true),
    restore: (id) => db.archive(id, false),
    reopen: () async {
      await db.shutdown();
      db.dispose();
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
  for (final entry in {
    'visitante': _guest,
    'conta offline': _account,
  }.entries) {
    test(
      'contrato de exemplar, conservação, mudança e lixeira — ${entry.key}',
      () async {
        final directory = await Directory.systemTemp.createTemp();
        Hive.init(directory.path);
        addTearDown(() async {
          await Hive.close();
          await directory.delete(recursive: true);
        });
        final adapter = await entry.value();
        final ids = await adapter.ids(adapter.source);
        expect(ids.toSet(), hasLength(2));
        expect(await adapter.search('  aUtOrA  '), ids.toSet());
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
        expect(await adapter.ids(adapter.source), [second]);
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.condition(adapter.destination, first), 'Bom');

        await adapter.archive(first);
        expect(await adapter.ids(adapter.destination), isEmpty);
        await adapter.restore(first);
        await adapter.reopen();
        expect(await adapter.ids(adapter.source), [second]);
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.condition(adapter.destination, first), 'Bom');
      },
    );
  }
}
