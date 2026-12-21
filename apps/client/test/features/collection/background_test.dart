import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';

void main() {
  test(
    'oferece cópia legada sem regravar um cofre com chave incompatível',
    () async {
      final temp = await Directory.systemTemp.createTemp('legacy-recovery');
      Hive.init(temp.path);
      addTearDown(() async {
        await Hive.close();
        await temp.delete(recursive: true);
      });
      final file = File('${temp.path}/db.sqlite');
      final key = await AesGcm.with256bits().newSecretKey();
      final wrongKey = await AesGcm.with256bits().newSecretKey();
      final state = {
        'collections': [
          {'id': 'a', 'name': 'A'},
        ],
        'copies': [
          {
            'id': 'legacy',
            'edition': {'id': 'ed', 'title': 'Livro'},
          },
        ],
        'shelves': [],
        'editions': [],
        'queue': [],
      };
      final seed = LibraryVault(NativeDatabase(file), key);
      await seed.write({...state, 'copies': []});
      await seed.close();
      final box = await Hive.openBox<String>('library_v1_legacy');
      await box.put('state', jsonEncode(state));
      final store = OfflineLibrary(
        AcervoApi(
          'https://test.invalid',
          MockClient((_) async => fail('Sem rede')),
          () => 'test',
        ),
        'legacy',
        vaultFactory: () async => LibraryVault(NativeDatabase(file), wrongKey),
      );
      addTearDown(store.shutdown);
      await expectLater(
        store.open(),
        throwsA(
          isA<LibraryFailure>().having(
            (error) => error.message,
            'mensagem',
            contains('cópia legada'),
          ),
        ),
      );
      expect((await store.backupBooks()).single['id'], 'legacy');
      expect(box.get('state'), jsonEncode(state));
      final original = LibraryVault(NativeDatabase(file), key);
      try {
        expect((await original.read())!['copies'], isEmpty);
      } finally {
        await original.close();
      }
    },
  );

  test(
    'migração mantém fila, worker confirma envio e não baixa catálogo',
    () async {
      final temp = await Directory.systemTemp.createTemp();
      Hive.init(temp.path);
      final file = File('${temp.path}/db.sqlite');
      final key = await AesGcm.with256bits().newSecretKey();
      final box = await Hive.openBox<String>('library_v1_one');
      await box.put(
        'state',
        jsonEncode({
          'collections': [
            {'id': 'a', 'name': 'A'},
          ],
          'shelves': [],
          'copies': [],
          'editions': [],
          'queue': [
            {
              'path': 'collection/acervos/a',
              'body': {'name': 'A'},
            },
          ],
        }),
      );
      var online = false;
      final sent = <String>[];
      final remote = AcervoApi(
        'https://local.invalid',
        MockClient((r) async {
          if (!online) throw http.ClientException('offline');
          sent.add(r.method);
          return http.Response('{}', 200);
        }),
        () => 'test',
      );
      OfflineLibrary make(bool bg) => OfflineLibrary(
        remote,
        'one',
        background: bg,
        vaultFactory: () async => LibraryVault(NativeDatabase(file), key),
      );
      final main = make(false);
      await main.open();
      expect(main.pending, 1);
      expect(box.get('state'), isNull);
      await main.shutdown();
      online = true;
      final worker = make(true);
      await worker.sync();
      expect(worker.pending, 0);
      expect(sent, ['PUT']);
      await worker.shutdown();
      final next = make(true);
      await next.open();
      expect(next.pending, 0);
      await next.shutdown();
      await Hive.close();
      await temp.delete(recursive: true);
    },
  );
}
