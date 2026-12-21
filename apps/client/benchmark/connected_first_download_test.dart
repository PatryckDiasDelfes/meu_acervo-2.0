import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:http/http.dart' as http;
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/collection/data/local/vault.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';

void main() {
  final owner = Platform.environment['COLD_START_OWNER'];
  final token = Platform.environment['COLD_START_TOKEN'];
  test(
    'acervo da conta sem cache contra Supabase local',
    () async {
      final directory = Directory.systemTemp.createTempSync('first-download');
      Hive.init(directory.path);
      addTearDown(() async {
        await Hive.close();
        await directory.delete(recursive: true);
      });
      final client = http.Client();
      addTearDown(client.close);
      final remote = AcervoApi('http://127.0.0.1:3000', client, () => token);
      for (final preview in [false, true, true, false, false, true]) {
        final store = OfflineLibrary(
          remote,
          owner!,
          vaultFactory: () async => LibraryVault(
            NativeDatabase.memory(),
            await AesGcm.with256bits().newSecretKey(),
          ),
        );
        try {
          final clock = Stopwatch()..start();
          final sync = store.sync();
          final first = preview ? await store.firstRemotePage() : null;
          if (preview) {
            expect(first, isNotNull);
            expect(first!.items.length, 30);
            expect(store.books, isEmpty);
          } else {
            await sync;
            expect(store.books.length, greaterThan(500));
          }
          final visible = clock.elapsedMilliseconds;
          await sync;
          expect(store.syncError, isNull);
          expect(store.books.length, greaterThan(500));
          // ignore: avoid_print
          print(
            'preview=$preview first_ms=$visible complete_ms=${clock.elapsedMilliseconds}',
          );
        } finally {
          await store.shutdown();
        }
      }
    },
    skip: owner == null || token == null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
