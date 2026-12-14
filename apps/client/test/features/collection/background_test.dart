import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';

void main() {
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
