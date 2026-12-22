import 'dart:async';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/registration_controller.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';

void main() {
  late Directory dir;
  late AcervoApi api;
  late bool online, lose, blocked, loseDestination;
  late List<http.Request> sent;
  late String collection;
  late int pages;
  late String revision;
  bool disconnectOnAck = false;
  Map<String, dynamic>? remoteChange;
  String? remoteCopyCollection;

  const edition = {
    'title': 'Teste',
    'editionId': 'ed',
    'label': 'Primeira',
    'category': 'book',
    'author': 'Autora',
  };
  setUp(() async {
    dir = await Directory.systemTemp.createTemp();
    Hive.init(dir.path);
    disconnectOnAck = false;
    loseDestination = false;
    remoteChange = null;
    remoteCopyCollection = null;
    sent = [];
    pages = 0;
    revision = 'v1';
    online = false;
    lose = false;
    blocked = false;
    api = AcervoApi(
      'https://test.invalid',
      MockClient((r) async {
        if (!online) throw http.ClientException('offline');
        final path = r.url.path;
        http.Response reply(Object data, [int status = 200]) =>
            http.Response.bytes(
              utf8.encode(jsonEncode(data)),
              status,
              headers: {'content-type': 'application/json'},
            );
        if (r.method == 'PUT') {
          sent.add(r);
          if (path.contains('/revisions/') && remoteChange != null) {
            final current = remoteChange;
            remoteChange = null;
            return reply({'message': 'Conflito', 'current': current}, 409);
          }
          if (blocked) return reply({'message': 'Conflito'}, 409);
          if (path.contains('/registrations/')) {
            remoteCopyCollection = path.split('/')[3];
            if (lose) {
              lose = false;
              throw http.ClientException('lost');
            }
            return reply({
              'copyIds': ['real'],
            });
          }
          if (path.contains('/destination/')) {
            final segments = path.split('/');
            final source = segments[3];
            final destination = segments[7];
            if (remoteCopyCollection == destination) return reply({});
            if (remoteCopyCollection != source) {
              return reply({'message': 'Origem desatualizada.'}, 409);
            }
            remoteCopyCollection = destination;
            if (loseDestination) {
              loseDestination = false;
              throw http.ClientException('lost transfer acknowledgement');
            }
            return reply({});
          }
          if (disconnectOnAck && path.contains('/revisions/')) {
            online = false;
            return reply({'version': 2});
          }
          return reply({});
        }
        if (path.endsWith('/acervos')) {
          return reply([
            {'id': collection, 'name': 'Meu Acervo', 'revision': revision},
          ]);
        }
        if (path.endsWith('/copies')) {
          pages++;
          return reply({
            'items': [
              {
                'id': 'real',
                'ordinal': 1,
                'quantity': 1,
                'edition': {...edition, 'id': 'ed', 'workId': 'work'},
              },
            ],
            'nextOffset': null,
          });
        }
        return reply([]);
      }),
      () => 'mock',
    );
  });
  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });
  Future<void> fill(OfflineLibrary db) async {
    final repo = RestLibraryRepository(db);
    collection = (await repo.acervos()).single.id;
    await db.request('catalog/contributions/work', body: edition);
    await repo.registerCopies(collection, 'reg', 'ed', 1);
  }

  test('pausa mantém a fila gravada e retoma pelo mesmo worker', () async {
    final db = OfflineLibrary(api, 'paused')..pause();
    addTearDown(db.dispose);
    await fill(db);
    online = true;
    final queued = db.pending;
    expect(queued, greaterThan(0));
    await db.sync();
    expect(db.pending, queued);
    expect(sent, isEmpty);
    db.resume();
    await db.sync();
    expect(db.pending, 0);
    expect(sent, hasLength(queued));
    final firstClose = db.shutdown();
    expect(db.shutdown(), same(firstClose));
    await firstClose;
  });

  test(
    'resposta tardia do upload de A não altera B ou apaga a fila de A',
    () async {
      final started = Completer<void>();
      final finish = Completer<void>();
      final delayed = AcervoApi(
        'https://test.invalid',
        MockClient((r) async {
          started.complete();
          await finish.future;
          return http.Response('{}', 200);
        }),
        () => 'mock',
      );
      final a = OfflineLibrary(delayed, 'a')..pause();
      await fill(a);
      final pending = a.pending;
      a.resume();
      final upload = a.sync();
      await started.future.timeout(const Duration(seconds: 3));
      await a.shutdown();
      final b = OfflineLibrary(api, 'b')..pause();
      addTearDown(b.dispose);
      final repo = RestLibraryRepository(b);
      final other = (await repo.acervos()).single.id;
      finish.complete();
      await upload;
      expect((await repo.copies(other, null, 0)).items, isEmpty);
      await expectLater(
        a.request('collection/acervos'),
        throwsA(isA<LibraryFailure>()),
      );
      a.dispose();
      final reopened = OfflineLibrary(api, 'a')..pause();
      addTearDown(reopened.dispose);
      await reopened.open();
      expect(reopened.pending, pending);
    },
  );
  test(
    'consulta inválida e inventário de outro acervo não expõem exemplares',
    () async {
      final db = OfflineLibrary(api, 'queries');
      addTearDown(db.dispose);
      await fill(db);
      final before = db.pending;
      for (final path in [
        'location',
        'inventory',
        'collection/acervos/x/copies/local-reg-1/inventory',
        'collection/acervos/x/copies/local-reg-1/location',
      ]) {
        await expectLater(db.request(path), throwsA(isA<LibraryFailure>()));
      }
      await expectLater(
        db.request(
          'collection/acervos/$collection/copies',
          query: {'offset': '-1'},
        ),
        throwsA(isA<LibraryFailure>()),
      );
      expect(db.pending, before);
    },
  );
  test(
    'lote com estante inválida e quantidade excessiva não alteram a fila',
    () async {
      final db = OfflineLibrary(api, 'commands');
      addTearDown(db.dispose);
      await fill(db);
      final before = db.pending;
      final base = 'collection/acervos/$collection';
      await expectLater(
        db.request(
          '$base/batch',
          body: {
            'destination': collection,
            'shelf': 'x',
            'ids': ['local-reg-1'],
          },
        ),
        throwsA(isA<LibraryFailure>()),
      );
      await expectLater(
        db.request(
          '$base/registrations/bad',
          body: {'quantity': 1001, 'editionId': 'ed'},
        ),
        throwsA(isA<LibraryFailure>()),
      );
      expect(db.pending, before);
      expect(
        (await RestLibraryRepository(
          db,
        ).copies(collection, null, 0)).items.single.id,
        'local-reg-1',
      );
    },
  );
  test(
    'cadastro reconhece duplicata, carrega estantes e bloqueia troca de acervo',
    () async {
      final db = OfflineLibrary(api, 'register');
      addTearDown(db.dispose);
      await fill(db);
      final repo = RestLibraryRepository(db);
      final target = (await repo.acervos()).single;
      final book = (await repo.copies(
        collection,
        null,
        0,
      )).items.single.edition;
      final library = LibraryController(repo, accountId: 'register')
        ..selected = target;
      addTearDown(library.dispose);
      final registration = RegistrationController(
        library,
        target,
        loadShelves: () async {
          final rows = await db.request(
            'collection/acervos/$collection/shelves',
          ) as List;
          return {
            for (final row in rows) row['id'] as String: row['name'] as String,
          };
        },
      );
      expect((await registration.prepare(book)).options, isEmpty);
      await db.request(
        'collection/acervos/$collection/shelves/s',
        body: {'name': 'Sala'},
      );
      final draft = await registration.prepare(book);
      expect(draft.duplicate, isTrue);
      expect(draft.options, {'s': 'Sala'});
      library.selected = null;
      expect(
        () => registration.submit(draft.id, book, 1, 's'),
        throwsA(isA<LibraryFailure>()),
      );
    },
  );
  test(
    'estante inicial persiste e sincroniza somente após receber os IDs',
    () async {
      final db = OfflineLibrary(api, 'shelf');
      final repo = RestLibraryRepository(db);
      collection = (await repo.acervos()).single.id;
      await db.request('catalog/contributions/work', body: edition);
      await db.request(
        'collection/acervos/$collection/shelves/s',
        body: {'name': 'Sala'},
      );
      final before = db.pending;
      await expectLater(
        repo.registerCopies(
          collection,
          'bad',
          'ed',
          1,
          initialShelf: 'foreign',
        ),
        throwsA(isA<Exception>()),
      );
      expect(db.pending, before);
      await repo.registerCopies(collection, 'reg', 'ed', 1, initialShelf: 's');
      expect(db.books.single['shelf'], 'Sala');
      await db.shutdown();
      final reopened = OfflineLibrary(api, 'shelf');
      addTearDown(reopened.shutdown);
      await reopened.open();
      expect(reopened.books.single['shelf'], 'Sala');
      online = true;
      await reopened.sync();
      expect(reopened.pending, 0);
      final registration = sent.firstWhere(
        (r) => r.url.path.contains('/registrations/'),
      );
      expect(jsonDecode(registration.body), {'editionId': 'ed', 'quantity': 1});
      final batch = jsonDecode(sent.last.body);
      expect(batch['ids'], ['real']);
      expect(batch['shelf'], 's');
    },
  );
  test('a verificação de migração cobre todos os dados persistidos', () {
    final state = <String, dynamic>{
      'collections': [
        {'id': 'collection-1', 'name': 'Meu Acervo'},
      ],
      'copies': [
        {'id': 'copy-1', 'title': 'Livro'},
      ],
      'editions': [
        {'id': 'edition-1', 'title': 'Edição'},
      ],
      'shelves': [
        {'id': 'shelf-1', 'name': 'Estante'},
      ],
      'queue': [
        {
          'path': 'collection/acervos',
          'body': {'name': 'Meu Acervo'},
        },
      ],
      'collector': '{"displayName":"Leitor"}',
      'device': 'device-1',
    };

    expect(isEquivalentLibraryDocument(state, state), isTrue);

    final changes = <String, dynamic>{
      'collections': [
        {'id': 'collection-2', 'name': 'Outro acervo'},
      ],
      'copies': [
        {'id': 'copy-2', 'title': 'Outro livro'},
      ],
      'editions': [
        {'id': 'edition-2', 'title': 'Outra edição'},
      ],
      'shelves': [
        {'id': 'shelf-2', 'name': 'Outra estante'},
      ],
      'queue': [
        {'path': 'operation-different'},
      ],
      'collector': '{"displayName":"Outro leitor"}',
      'device': 'device-2',
    };
    for (final entry in changes.entries) {
      expect(
        isEquivalentLibraryDocument(state, {...state, entry.key: entry.value}),
        isFalse,
        reason: 'A migração deve detectar divergência em ${entry.key}.',
      );
    }
  });

  for (final later in [true, false]) {
    test(
      'confirma conflito antes da queda de rede, edição posterior $later',
      () async {
        final db = OfflineLibrary(api, 'ack');
        await fill(db);
        await db.revise('reg:1', tag: 'Minha');
        if (later) await db.revise('reg:1', position: 'B2');
        remoteChange = {
          'version': 1,
          'archived': false,
          'position': 'A1',
          'tag': 'Outra',
        };
        disconnectOnAck = true;
        online = true;
        await db.sync();
        await db.resolveRevision(db.review!, {'tag': false});
        expect(db.books.single['tag'], 'Outra');
        await db.shutdown();
        final reopened = OfflineLibrary(api, 'ack');
        await reopened.open();
        expect(reopened.books.single['tag'], 'Outra');
        expect(reopened.books.single['position'], later ? 'B2' : 'A1');
        expect(reopened.pending, later ? 1 : 0);
        await reopened.shutdown();
      },
    );
  }
  for (final sameField in [true, false]) {
    test(
      'duas instalações editam ${sameField ? "a etiqueta" : "etiqueta e posição"}',
      () async {
        final db = OfflineLibrary(api, 'merge');
        addTearDown(db.dispose);
        await fill(db);
        await db.revise('reg:1', tag: 'Minha');
        remoteChange = {
          'version': 1,
          'archived': false,
          'position': 'A1',
          'tag': sameField ? 'Outra' : '',
        };
        online = true;
        await db.sync();
        final attempts = sent
            .where((r) => r.url.path.contains('/revisions/'))
            .toList();
        if (sameField) {
          expect(db.pending, 1);
          expect(db.conflict, contains('etiqueta'));
          expect(attempts.length, 1);
          expect(db.review!.fields, ['tag']);
          await db.resolveRevision(db.review!, {'tag': false});
          expect(db.pending, 0);
          expect(jsonDecode(sent.last.body)['tag'], 'Outra');
          expect(jsonDecode(sent.last.body)['position'], 'A1');
        } else {
          expect(attempts.length, 2);
          expect(attempts.first.url, attempts.last.url);
          final retry = jsonDecode(attempts.last.body);
          expect(retry['tag'], 'Minha');
          expect(retry['version'], 1);
          expect(retry['position'], 'A1');
          expect(db.pending, 0);
        }
      },
    );
  }
  test('manifesto evita novo download e detecta mudança de versão', () async {
    final db = OfflineLibrary(api, 'a');
    addTearDown(db.dispose);
    await fill(db);
    online = true;
    await db.sync();
    expect(pages, 1);
    await db.sync();
    expect(pages, 1);
    revision = 'v2';
    await db.sync();
    expect(pages, 2);
    await db.request(
      'collection/acervos/$collection/shelves/s',
      body: {'name': 'Sala'},
    );
    await db.sync();
    expect(pages, 3);
  });
  test(
    'recusa de lote permite cancelar e recuperar a posição do servidor',
    () async {
      final db = OfflineLibrary(api, 'a');
      addTearDown(db.dispose);
      await fill(db);
      online = true;
      await db.sync();
      await db.request(
        'collection/acervos/$collection/batch',
        body: {
          'destination': collection,
          'ids': ['real'],
          'shelf': null,
        },
      );
      blocked = true;
      await db.sync();
      expect(db.canCancelMove, true);
      expect(jsonDecode(sent.last.body)['expectedShelves'], ['-']);
      await db.cancelRejectedMove();
      expect(db.pending, 0);
      expect(db.conflict, isNull);
      expect(db.books.single['id'], 'real');
    },
  );

  test(
    'lixeira preserva exemplar, etiqueta e posição após reiniciar sem rede',
    () async {
      var db = OfflineLibrary(api, 'a');
      await fill(db);
      await db.revise('reg:1', tag: 'Especial', position: 'Sala 01');
      await db.archive('local-reg-1', true);
      expect(db.books, isEmpty);
      expect(
        (await RestLibraryRepository(db).copies(collection, null, 0)).items,
        isEmpty,
      );
      final device = db.device;
      await db.shutdown();
      await Hive.close();
      db = OfflineLibrary(api, 'a');
      addTearDown(db.dispose);
      await db.open();
      expect(db.device, device);
      expect(db.trash.single['tag'], 'Especial');
      await db.archive('local-reg-1', false);
      expect(db.books.single['copyVersion'], 3);
      expect(db.books.single['position'], 'Sala 01');
      expect(db.pending, 6);
    },
  );
  test('reabre sem internet, pesquisa e separa contas', () async {
    var db = OfflineLibrary(api, 'a');
    await fill(db);
    db.dispose();
    await Hive.close();
    db = OfflineLibrary(api, 'a');
    final other = OfflineLibrary(api, 'b');
    addTearDown(db.dispose);
    addTearDown(other.dispose);
    final repo = RestLibraryRepository(db);
    expect(
      (await repo.copies(
        collection,
        null,
        0,
        query: 'autora',
      )).items.single.edition.title,
      'Teste',
    );
    expect(db.pending, 3);
    expect(
      (await RestLibraryRepository(other).copies(collection, null, 0)).items,
      isEmpty,
    );
    await db.sync();
    expect(db.pending, 3);
    expect(db.offline, isTrue);
  });
  test(
    'resposta perdida preserva identidade e resolve IDs antes de mover',
    () async {
      final db = OfflineLibrary(api, 'a');
      addTearDown(db.dispose);
      await fill(db);
      final base = 'collection/acervos/$collection';
      await db.request('$base/shelves/s', body: {'name': 'Sala'});
      await db.request(
        '$base/batch',
        body: {
          'ids': ['local-reg-1'],
          'destination': collection,
          'shelf': 's',
        },
      );
      expect(
        (await RestLibraryRepository(
          db,
        ).copies(collection, null, 0)).items.single.shelf,
        'Sala',
      );
      online = true;
      lose = true;
      await db.sync();
      expect(db.pending, 3);
      await db.sync();
      expect(db.pending, 0);
      expect(sent[2].url, sent[3].url);
      expect(jsonDecode(sent.last.body)['ids'], ['real']);
      expect(jsonDecode(sent.last.body)['operationId'], isNotEmpty);
      expect(
        (await RestLibraryRepository(
          db,
        ).copies(collection, null, 0)).items.single.id,
        'real',
      );
    },
  );
  test(
    'transferência offline valida destino e mantém um único acervo proprietário',
    () async {
      final db = OfflineLibrary(api, 'move-validation');
      addTearDown(db.dispose);
      await fill(db);
      final repo = RestLibraryRepository(db);
      const destination =
          '11111111-1111-4111-8111-111111111111';
      await repo.createAcervo(destination, 'Destino');

      final beforeInvalid = db.pending;
      await expectLater(
        repo.move(collection, 'local-reg-1', '22222222-2222-4222-8222-222222222222'),
        throwsA(isA<LibraryFailure>()),
      );
      await expectLater(
        repo.move(collection, 'local-reg-1', collection),
        throwsA(isA<LibraryFailure>()),
      );
      expect(db.pending, beforeInvalid);
      expect(
        (await repo.copies(collection, null, 0)).items.single.id,
        'local-reg-1',
      );

      await repo.move(collection, 'local-reg-1', destination);
      expect((await repo.copies(collection, null, 0)).items, isEmpty);
      expect(
        (await repo.copies(destination, null, 0)).items.single.id,
        'local-reg-1',
      );
      expect(
        db.books.where((copy) => copy['id'] == 'local-reg-1').length,
        1,
      );

      await db.shutdown();
      await Hive.close();
      final reopened = OfflineLibrary(api, 'move-validation')..pause();
      addTearDown(reopened.dispose);
      await reopened.open();
      final restored = RestLibraryRepository(reopened);
      expect((await restored.copies(collection, null, 0)).items, isEmpty);
      expect(
        (await restored.copies(destination, null, 0)).items.single.id,
        'local-reg-1',
      );
      expect(
        reopened.books.where((copy) => copy['id'] == 'local-reg-1').length,
        1,
      );
    },
  );

  test(
    'replay ordenado retoma transferência após resposta perdida e reinício',
    () async {
      var db = OfflineLibrary(api, 'move-replay');
      await fill(db);
      final repo = RestLibraryRepository(db);
      const firstDestination =
          '33333333-3333-4333-8333-333333333333';
      const secondDestination =
          '44444444-4444-4444-8444-444444444444';
      await repo.createAcervo(firstDestination, 'Destino 1');
      await repo.createAcervo(secondDestination, 'Destino 2');
      await repo.move(collection, 'local-reg-1', firstDestination);
      await repo.move(firstDestination, 'local-reg-1', secondDestination);
      expect(db.books.single['collection'], secondDestination);
      expect(
        db.books.where((copy) => copy['id'] == 'local-reg-1').length,
        1,
      );

      await db.shutdown();
      await Hive.close();
      db = OfflineLibrary(api, 'move-replay', background: true);
      await db.open();
      addTearDown(db.dispose);
      expect(db.books.single['collection'], secondDestination);

      online = true;
      loseDestination = true;
      await db.sync();
      expect(db.pending, greaterThan(0));
      await db.shutdown();
      await Hive.close();

      final resumed = OfflineLibrary(
        api,
        'move-replay',
        background: true,
      );
      addTearDown(resumed.dispose);
      await resumed.open();
      expect(resumed.pending, greaterThan(0));
      expect(resumed.books.single['collection'], secondDestination);

      await resumed.sync();
      expect(resumed.pending, 0);
      final transfers = sent
          .where((request) => request.url.path.contains('/destination/'))
          .toList();
      expect(transfers, hasLength(3));
      expect(transfers[0].url.path, transfers[1].url.path);
      expect(
        transfers[0].url.path,
        contains('/$collection/copies/real/destination/$firstDestination'),
      );
      expect(
        transfers[2].url.path,
        contains('/$firstDestination/copies/real/destination/$secondDestination'),
      );
      expect(
        resumed.books.where((copy) => copy['id'] == 'local-reg-1').length,
        1,
      );
    },
  );

  test('conflito preserva alterações e permite nova tentativa', () async {
    final db = OfflineLibrary(api, 'a');
    addTearDown(db.dispose);
    await fill(db);
    online = true;
    blocked = true;
    await db.sync();
    expect(db.conflict, 'Conflito');
    expect(db.pending, 3);
    blocked = false;
    await db.sync();
    expect(db.conflict, isNull);
    expect(db.pending, 0);
  });
}
