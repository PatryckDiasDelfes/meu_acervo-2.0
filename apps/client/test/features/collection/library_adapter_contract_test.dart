import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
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
});

Future<_Adapter> _guest() async {
  final library = GuestLibrary.local();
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
  );
}

Future<_Adapter> _account() async {
  final client = MockClient((_) async => throw StateError('sem conexão'));
  addTearDown(client.close);
  final api = AcervoApi('https://test.invalid', client, () => 'ficticio');
  final db = OfflineLibrary(api, 'contract')..pause();
  addTearDown(() async {
    await db.shutdown();
    db.dispose();
  });
  final repository = RestLibraryRepository(db);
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
        final first = ids.first;
        final second = ids.last;
        await adapter.updateCondition(adapter.source, first, '');
        await expectLater(
          adapter.updateCondition(adapter.source, first, ''),
          throwsA(anything),
        );
        expect(await adapter.condition(adapter.source, first), 'Bom');

        await adapter.move(first);
        await expectLater(adapter.move(first), throwsA(anything));
        expect(await adapter.ids(adapter.source), [second]);
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.condition(adapter.destination, first), 'Bom');

        await adapter.archive(first);
        expect(await adapter.ids(adapter.destination), isEmpty);
        await adapter.restore(first);
        expect(await adapter.ids(adapter.destination), [first]);
        expect(await adapter.condition(adapter.destination, first), 'Bom');
      },
    );
  }
}
