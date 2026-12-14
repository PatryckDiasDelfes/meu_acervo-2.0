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
  Future<void> checkpoint() async {}
  @override
  Future<void> close() async {}
}

void main() {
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
      await db.sync();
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
