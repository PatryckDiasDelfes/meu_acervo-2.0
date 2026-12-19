import "dart:io";

import "package:cryptography/cryptography.dart";
import "package:drift/native.dart";

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';

class _Vault extends Fake implements LibraryVault {
  int saves = 0;
  String disk = 'old';
  @override
  Future<Document?> read({bool backup = false}) async => {
    'collections': [
      {'id': 'a', 'revision': disk, 'name': 'A'},
    ],
  };
  @override
  Future<void> write(Document state) async {
    if (++saves == 1) throw Exception('disk full');
    disk = state['collections'][0]['revision'];
  }

  @override
  Future<void> checkpoint({
    bool discardDownloadPages = false,
    bool preserveRecovery = false,
  }) async {}
  @override
  Future<void> close() async {}
}

void main() {
  test(
    'manifesto vazio remove o estado ativo e guarda a cópia anterior',
    () async {
      final tmp = await Directory.systemTemp.createTemp('empty-pull');
      addTearDown(() => tmp.delete(recursive: true));
      final file = File('${tmp.path}/vault.db');
      final key = await AesGcm.with256bits().newSecretKey();
      LibraryVault vault() => LibraryVault(NativeDatabase(file), key);
      final seed = vault();
      await seed.write({
        'collections': [
          {'id': 'a', 'name': 'A'},
        ],
        'copies': [
          {
            'id': 'copy',
            'collection': 'a',
            'edition': {'id': 'ed', 'title': 'Livro'},
          },
        ],
        'shelves': [],
        'editions': [],
        'queue': [],
      });
      await seed.close();
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((request) async {
          expect(request.method, 'GET');
          return http.Response('[]', 200);
        }),
        () => 'test',
      );
      OfflineLibrary create() =>
          OfflineLibrary(api, 'empty-pull', vaultFactory: () async => vault());
      final store = create();
      await store.sync();
      expect(store.books, isEmpty);
      expect((await store.backupBooks()).single['id'], 'copy');
      await store.shutdown();
      final reopened = create();
      addTearDown(reopened.shutdown);
      await reopened.open();
      expect(await reopened.request(OfflineLibrary.root), isEmpty);
      expect(reopened.pending, 0);
    },
  );

  test(
    'retoma o segundo acervo sem perder páginas ao processar o primeiro',
    () async {
      final tmp = await Directory.systemTemp.createTemp('resume');
      addTearDown(() => tmp.delete(recursive: true));
      final file = File('${tmp.path}/vault.db');
      final key = await AesGcm.with256bits().newSecretKey();
      LibraryVault vault() => LibraryVault(NativeDatabase(file), key);
      final seed = vault();
      await seed.write({
        'collections': [
          {'id': 'a', 'name': 'A', 'revision': 'old'},
        ],
        'queue': [],
        'copies': [],
        'editions': [],
        'shelves': [],
      });
      await seed.close();
      var first = 0, second = 0;
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((r) async {
          Object body = [];
          if (r.url.path.endsWith('acervos')) {
            body = [
              {'id': 'z', 'name': '0', 'revision': 'newZ', 'syncPageSize': 500},
              {'id': 'a', 'name': 'A', 'revision': 'new', 'syncPageSize': 500},
            ];
          } else if (r.url.path.endsWith('sync')) {
            final start = jsonDecode(r.body)['after'] == null;
            final z = r.url.path.contains('/z/');
            if (!z && start) first++;
            if (!z && !start && ++second == 1) {
              throw http.ClientException('offline');
            }
            body = {
              'items': [
                {
                  'id': z
                      ? (start ? 'c' : 'd')
                      : start
                      ? 'a'
                      : 'b',
                  'edition': {'id': 'ed', 'title': 'Livro privado'},
                },
              ],
              'next': start ? (z ? 'c' : 'a') : null,
            };
          }
          return http.Response(jsonEncode(body), 200);
        }),
        () => 'test',
      );
      OfflineLibrary create() =>
          OfflineLibrary(api, 'test', vaultFactory: () async => vault());
      final original = create();
      await original.sync();
      expect(original.books, isEmpty);
      await original.shutdown();
      expect(
        latin1.decode(await file.readAsBytes()),
        isNot(contains('Livro privado')),
      );
      final reopened = create();
      addTearDown(reopened.shutdown);
      await reopened.sync();
      expect(reopened.books.length, 4);
      expect(first, 1);
      expect(second, 2);
    },
  );

  test(
    'retoma do SQLite após fechar e reabrir sem publicar uma página parcial',
    () async {
      final tmp = await Directory.systemTemp.createTemp('resume');
      addTearDown(() => tmp.delete(recursive: true));
      final file = File('${tmp.path}/vault.db');
      final key = await AesGcm.with256bits().newSecretKey();
      LibraryVault vault() => LibraryVault(NativeDatabase(file), key);
      final seed = vault();
      await seed.write({
        'collections': [
          {'id': 'a', 'name': 'A', 'revision': 'old'},
        ],
        'queue': [],
        'copies': [],
        'editions': [],
        'shelves': [],
      });
      await seed.close();
      var first = 0, second = 0;
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((r) async {
          Object body = [];
          if (r.url.path.endsWith('acervos')) {
            body = [
              {'id': 'a', 'name': 'A', 'revision': 'new', 'syncPageSize': 500},
            ];
          } else if (r.url.path.endsWith('sync')) {
            final start = jsonDecode(r.body)['after'] == null;
            if (start) first++;
            if (!start && ++second == 1) throw http.ClientException('offline');
            body = {
              'items': [
                {
                  'id': start ? 'a' : 'b',
                  'edition': {'id': 'ed', 'title': 'Livro privado'},
                },
              ],
              'next': start ? 'a' : null,
            };
          }
          return http.Response(jsonEncode(body), 200);
        }),
        () => 'test',
      );
      OfflineLibrary create() =>
          OfflineLibrary(api, 'test', vaultFactory: () async => vault());
      final original = create();
      await original.sync();
      expect(original.books, isEmpty);
      await original.shutdown();
      expect(
        latin1.decode(await file.readAsBytes()),
        isNot(contains('Livro privado')),
      );
      final reopened = create();
      addTearDown(reopened.shutdown);
      await reopened.sync();
      expect(reopened.books.length, 2);
      expect(first, 1);
      expect(second, 2);
    },
  );
  test(
    'retoma página interrompida e só confirma após gravação durável',
    () async {
      final vault = _Vault();
      int first = 0, second = 0;
      final api = AcervoApi(
        'https://test.invalid',
        MockClient((r) async {
          final path = r.url.path;
          Object body = [];
          if (path.endsWith('acervos')) {
            body = [
              {'id': 'a', 'name': 'A', 'revision': 'new', 'syncPageSize': 500},
            ];
          } else if (path.endsWith('sync')) {
            final after = jsonDecode(r.body)['after'];
            if (after == null) {
              first++;
              body = {
                'items': [
                  {
                    'id': 'c',
                    'edition': {'id': 'e'},
                  },
                ],
                'next': 'c',
              };
            } else {
              expect(after, 'c');
              if (++second == 1) throw http.ClientException('offline');
              body = {
                'items': [
                  {
                    'id': 'd',
                    'edition': {'id': 'e'},
                  },
                ],
              };
            }
          }
          return http.Response(jsonEncode(body), 200);
        }),
        () => 'test',
      );
      final db = OfflineLibrary(api, 'test', vaultFactory: () async => vault);
      addTearDown(db.shutdown);
      await db.open();
      final pending = db.sync();
      expect(db.sync(), same(pending));
      await pending;
      expect(db.offline, true);
      await db.sync();
      expect(first, 1);
      expect(db.books, isEmpty);
      expect(db.syncError, contains('espaço'));
      await db.sync();
      expect(db.offline, false);
      expect(vault.disk, 'new');
      expect(db.books.length, 2);
      expect(vault.saves, 2);
      await db.sync();
      expect(first, 2);
    },
  );
}
