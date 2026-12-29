import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('guest-library-');
    Hive.init(directory.path);
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('move só uma cópia, preserva identidade e não perde dados em destino inválido', () async {
    final library = GuestLibrary.local();
    expect((await library.collections()).single.name, 'Meu Acervo');
    final destination = await library.createCollection('Escritório');
    final copies = await library.save(
      title: 'Aurora',
      author: '',
      location: 'Sala',
      quantity: 2,
      workId: 'work-move-test',
    );
    expect(copies.map((c) => c.id).toSet(), hasLength(2));
    expect(copies.map((c) => c.localEditionId).toSet(), hasLength(1));
    final first = copies.first;
    await expectLater(
      library.save(
        id: first.id,
        title: first.title,
        author: '',
        location: '',
        destination: 'inexistente',
      ),
      throwsStateError,
    );
    expect(await library.load(), hasLength(2));
    await library.save(
      id: first.id,
      title: first.title,
      author: '',
      location: 'A',
      condition: 'Bom',
      destination: destination.id,
    );
    expect((await library.load()).single.id, copies.last.id);
    final moved = (await library.load(collectionId: destination.id)).single;
    expect(moved.id, first.id);
    expect(moved.location, 'A');
    expect(moved.condition, 'Bom');
    expect(moved.workId, 'work-move-test');
    expect(moved.localEditionId, copies.last.localEditionId);
  });

  test(
    'edita conservação de vários exemplares atomicamente e permite desfazer',
    () async {
      final library = GuestLibrary.local();
      final saved = await library.save(
        title: 'Coleção',
        author: 'Autora',
        location: 'Estante A',
        quantity: 2,
        workId: 'work-condition-test',
      );
      final ids = saved.map((copy) => copy.id).toSet();

      final previous = await library.setCopyConditions(
        defaultGuestCollection.id,
        {for (final id in ids) id: 'Muito bom'},
      );
      expect(previous, {for (final copy in saved) copy.id: ''});
      final conditioned = await library.load();
      expect(
        conditioned.map((copy) => copy.condition),
        everyElement('Muito bom'),
      );
      expect(
        conditioned.map((copy) => copy.workId),
        everyElement('work-condition-test'),
      );

      await expectLater(
        library.setCopyConditions(
          defaultGuestCollection.id,
          previous,
          expected: 'Bom',
        ),
        throwsStateError,
      );
      expect(
        (await library.load()).map((copy) => copy.condition),
        everyElement('Muito bom'),
      );

      await library.setCopyConditions(
        defaultGuestCollection.id,
        previous,
        expected: 'Muito bom',
      );
      expect(
        (await library.load()).map((copy) => copy.condition),
        everyElement(''),
      );
    },
  );

  test(
    'edita metadados de série sem criar evento financeiro e permite desfazer',
    () async {
      final library = GuestLibrary.local();
      final saved = await library.save(
        title: 'Volume inicial',
        author: 'Autora',
        location: 'Estante A',
        workId: 'work-series-test',
        inventory: const Inventory(
          series: 'Série antiga',
          volume: 1,
          total: 3,
          paid: 2590,
          value: 4000,
          source: 'Livraria',
          date: '2026-12-01',
          history: ['Compra original'],
        ),
      );
      final original = saved.single;
      final beforeEvents = original.inventory.history;
      final previous = await library.setCopySeriesMetadata(
        defaultGuestCollection.id,
        {
          original.id: {'series': 'Série revisada', 'volume': 2, 'total': 4},
        },
        expectedVersions: {original.id: 0},
      );
      var updated = (await library.load()).single;
      expect(updated.inventory.series, 'Série revisada');
      expect(updated.inventory.volume, 2);
      expect(updated.inventory.total, 4);
      expect(updated.metadataVersion, 1);
      expect(updated.workId, 'work-series-test');
      expect(updated.inventory.paid, 2590);
      expect(updated.inventory.value, 4000);
      expect(updated.inventory.source, 'Livraria');
      expect(updated.inventory.date, '2026-12-01');
      expect(updated.inventory.history, beforeEvents);
      await library.save(
        id: original.id,
        title: original.title,
        author: original.author,
        location: original.location,
      );
      updated = (await library.load()).single;
      expect(updated.metadataVersion, 1);

      await expectLater(
        library.setCopySeriesMetadata(
          defaultGuestCollection.id,
          previous.map(
            (id, values) => MapEntry(id, {
              'series': values['series'],
              'volume': values['volume'],
              'total': values['total'],
            }),
          ),
          expectedVersions: {original.id: 0},
        ),
        throwsStateError,
      );
      await library.setCopySeriesMetadata(
        defaultGuestCollection.id,
        previous.map(
          (id, values) => MapEntry(id, {
            'series': values['series'],
            'volume': values['volume'],
            'total': values['total'],
          }),
        ),
        expectedVersions: {
          original.id: previous[original.id]!['expectedVersion'] as int,
        },
      );
      updated = (await library.load()).single;
      expect(updated.inventory.series, 'Série antiga');
      expect(updated.workId, 'work-series-test');
      expect(updated.inventory.volume, 1);
      expect(updated.metadataVersion, 2);
      expect(updated.inventory.history, beforeEvents);
      await library.setCopyConditions(defaultGuestCollection.id, {
        original.id: 'Muito bom',
      });
      updated = (await library.load()).single;
      expect(updated.metadataVersion, 2);
      expect(updated.workId, 'work-series-test');
    },
  );

  test(
    'capa pessoal permanece por exemplar após mudar título, ISBN e acervo',
    () async {
      final lib = GuestLibrary.local();
      final copies = await lib.save(
        title: 'Original',
        author: 'Autora',
        location: '',
        quantity: 2,
        isbn: '9788535914849',
        coverBytes: Uint8List.fromList([1, 2, 3]),
      );
      final target = await lib.createCollection('Destino');
      final id = copies.first.id;
      await lib.save(
        id: id,
        title: 'Revisado',
        author: 'Autora',
        isbn: '',
        destination: target.id,
        location: '',
      );
      final moved = (await lib.load(collectionId: target.id)).single;
      expect(await lib.coverFor(moved), [1, 2, 3]);
      final changed = await lib.save(
        collectionId: target.id,
        id: id,
        title: 'Revisado',
        author: 'Autora',
        location: '',
        coverBytes: Uint8List.fromList([9, 8]),
      );
      expect(await lib.coverFor(changed.single), [9, 8]);
      expect(await lib.coverFor((await lib.load()).single), [1, 2, 3]);
      await lib.removePersonalCover(changed.single.id);
      expect(await lib.personalCoverFor(changed.single), isNull);
      expect(await lib.coverFor((await lib.load()).single), [1, 2, 3]);
    },
  );

  test('persiste bytes da capa no cadastro e na edição após reabrir', () async {
    final library = GuestLibrary.local();
    final bytes = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    var copies = await library.save(
      title: 'Livro com capa',
      author: 'Autora',
      location: '',
      isbn: '9788535914849',
      coverBytes: bytes,
    );
    expect(await library.coverFor(copies.single), bytes);

    await Hive.close();
    final reopened = GuestLibrary.local();
    expect(await reopened.coverFor(copies.single), bytes);
    copies = await reopened.save(
      id: copies.single.id,
      title: 'Livro com capa revisado',
      author: 'Autora',
      location: '',
      isbn: '9788535914849',
      coverBytes: Uint8List.fromList([1, 2, 3, 4]),
    );
    expect(copies.single.title, 'Livro com capa revisado');
    expect(await reopened.coverFor(copies.single), [1, 2, 3, 4]);
  });

  test(
    'persiste cinco exemplares, edita, remove e exporta após reabrir',
    () async {
      final library = GuestLibrary.local();

      await Future.wait([
        for (var i = 1; i <= 5; i++)
          library.save(
            title: 'Livro $i',
            author: 'Autora',
            location: 'Estante A',
          ),
      ]);
      final originals = await library.load();
      expect(originals.map((copy) => copy.id).toSet(), hasLength(5));
      final firstId = originals.first.id;
      await library.save(
        id: firstId,
        title: 'Livro revisado',
        author: 'Autora',
        location: 'Estante B',
      );
      await library.remove(originals.last.id);
      await Hive.close();

      final reopened = GuestLibrary.local();
      final copies = await reopened.load();
      expect(
        copies.map((copy) => copy.id),
        originals.take(4).map((copy) => copy.id),
      );
      expect(copies.first.title, 'Livro revisado');
      expect(copies.first.location, 'Estante B');
      final exported =
          jsonDecode(reopened.export(copies)) as Map<String, dynamic>;
      expect(exported['version'], 1);
      expect((exported['copies'] as List).first['id'], firstId);
    },
  );

  test(
    'lê exemplares gravados pela versão anterior sem perder dados',
    () async {
      final box = await Hive.openBox<String>('guest_library');
      await box.put(
        'snapshot',
        jsonEncode({
          'format': 'meu-acervo-visitante',
          'version': 1,
          'copies': [
            {
              'id': 'legacy-copy',
              'title': 'Livro antigo',
              'author': 'Autora',
              'location': 'Estante A',
            },
          ],
        }),
      );

      final copies = await GuestLibrary.local().load();
      expect(copies, hasLength(1));
      expect(copies.single.id, 'legacy-copy');
      expect(copies.single.title, 'Livro antigo');
      expect(copies.single.location, 'Estante A');
      expect(copies.single.isbn, isEmpty);
      expect(copies.single.condition, isEmpty);
      expect(copies.single.workId, isNull);
    },
  );

  test('lê capas gravadas com a chave de edição da versão anterior', () async {
    final box = await Hive.openBox<String>('guest_library');
    const title = 'Livro antigo';
    const author = 'Autora';
    final legacyKey = jsonEncode([title.toLowerCase(), author.toLowerCase()]);
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final coverId = 'cover-${sha256.convert(utf8.encode(legacyKey))}';
    await box.put(coverId, base64Encode(bytes));

    final copy = GuestCopy(
      id: 'legacy-cover',
      title: title,
      author: author,
      location: '',
    );
    expect(await GuestLibrary.local().cover(copy.editionKey), bytes);
  });

  test('preserva o snapshot ao encontrar um formato desconhecido', () async {
    final box = await Hive.openBox<String>('guest_library');
    const snapshot = '{"version":2,"copies":[]}';
    await box.put('snapshot', snapshot);
    final library = GuestLibrary.local();

    await expectLater(library.load(), throwsFormatException);
    await expectLater(
      library.save(title: 'Livro', author: '', location: ''),
      throwsFormatException,
    );
    expect(box.get('snapshot'), snapshot);
  });
  test('preserva o acervo antigo e separa os exemplares por acervo', () async {
    final library = GuestLibrary.local();
    final original = await library.save(
      title: 'Original',
      author: '',
      location: '',
    );
    final added = await library.createCollection('Segunda coleção');
    await library.save(
      collectionId: added.id,
      title: 'Outro',
      author: '',
      location: '',
    );
    await Hive.close();

    final reopened = GuestLibrary.local();
    expect(await reopened.collections(), [defaultGuestCollection, added]);
    expect((await reopened.load()).single.id, original.single.id);
    expect((await reopened.load(collectionId: added.id)).single.title, 'Outro');
  });
  test('não move um exemplar se o destino já contém o mesmo ID', () async {
    final library = GuestLibrary.local();
    final destination = await library.createCollection('Destino');
    final saved = await library.save(
      title: 'Exemplar único',
      author: 'Autora',
      location: '',
    );
    await library.save(
      id: saved.single.id,
      collectionId: defaultGuestCollection.id,
      destination: destination.id,
      title: saved.single.title,
      author: saved.single.author,
      location: '',
    );
    final box = await Hive.openBox<String>('guest_library');
    await box.put(defaultGuestCollection.id, library.export([saved.single]));

    await expectLater(
      library.save(
        id: saved.single.id,
        collectionId: destination.id,
        destination: defaultGuestCollection.id,
        title: saved.single.title,
        author: saved.single.author,
        location: '',
      ),
      throwsStateError,
    );
    expect((await library.load()).single.id, saved.single.id);
    expect(
      (await library.load(collectionId: destination.id)).single.id,
      saved.single.id,
    );
  });

  test('lixeira e restauração preservam identidade e exemplar único', () async {
    final library = GuestLibrary.local();
    final saved = await library.save(
      title: 'Livro restaurável',
      author: 'Autora',
      location: 'Estante A',
      workId: 'work-trash-test',
    );
    final copyId = saved.single.id;
    await library.remove(copyId);
    expect(await library.load(), isEmpty);
    expect(
      (await library.trash(defaultGuestCollection.id)).single.workId,
      'work-trash-test',
    );
    await library.restore(defaultGuestCollection.id, copyId);
    final restored = await library.load();
    expect(restored, hasLength(1));
    expect(restored.single.id, copyId);
    expect(restored.single.workId, 'work-trash-test');
  });

  test(
    'atribui workId apenas pela edição interna e rejeita conflito sem perda',
    () async {
      final library = GuestLibrary.local();
      final saved = await library.save(
        title: 'Livro local',
        author: 'Autora',
        location: 'Estante A',
        quantity: 2,
      );
      await library.assignCanonicalWorkIds(defaultGuestCollection.id, {
        saved.first.id: 'work-catalog-1',
      });
      var copies = await library.load();
      expect(copies.first.workId, 'work-catalog-1');
      expect(copies.last.workId, isNull);
      expect(copies.first.location, 'Estante A');

      await expectLater(
        library.assignCanonicalWorkIds(defaultGuestCollection.id, {
          saved.first.id: 'work-different',
          saved.last.id: 'work-catalog-2',
        }),
        throwsStateError,
      );
      copies = await library.load();
      expect(copies.first.workId, 'work-catalog-1');
      expect(copies.last.workId, isNull);
      expect(copies, hasLength(2));
    },
  );

  test('persiste workId canônico sem quebrar snapshots antigos', () async {
    final library = GuestLibrary.local();
    final saved = await library.save(
      title: 'One Piece',
      author: 'Eiichiro Oda',
      location: '',
      isbn: '978-85-12345678',
      workId: 'work-one-piece',
    );

    await Hive.close();
    final reopened = GuestLibrary.local();
    final loaded = await reopened.load();

    expect(loaded.single.id, saved.single.id);
    expect(loaded.single.workId, 'work-one-piece');
    expect(loaded.single.editionKey, 'isbn:9788512345678');
    final edited = await reopened.save(
      id: loaded.single.id,
      title: loaded.single.title,
      author: loaded.single.author,
      location: loaded.single.location,
    );
    expect(edited.single.workId, 'work-one-piece');
  });
}
