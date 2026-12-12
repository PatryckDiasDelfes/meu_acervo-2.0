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
  late bool online, lose, blocked;
  late List<http.Request> sent;
  late String collection;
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
    sent = [];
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
          if (blocked) return reply({'message': 'Conflito'}, 409);
          if (path.contains('/registrations/')) {
            if (lose) {
              lose = false;
              throw http.ClientException('lost');
            }
            return reply({
              'copyIds': ['real'],
            });
          }
          return reply({});
        }
        if (path.endsWith('/acervos')) {
          return reply([
            {'id': collection, 'name': 'Meu Acervo'},
          ]);
        }
        if (path.endsWith('/copies')) {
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
