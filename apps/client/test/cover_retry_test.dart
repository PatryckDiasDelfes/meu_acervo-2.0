import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';

void main() {
  test(
    'falha permite nova tentativa e acesso negado nunca usa cache',
    () async {
      var status = 0;
      Uint8List? local;
      final client = MockClient((_) async {
        if (status == 0) throw http.ClientException('offline');
        return http.Response.bytes([42], status);
      });
      addTearDown(client.close);
      final repo = RestCoverRepository(
        AcervoApi('https://example.com', client, () => 'test'),
        readCover: (_) async => local,
        storeCover: (_, value) async {
          local = value;
        },
      );
      final controller = CoverPreviewsController(repo);
      addTearDown(controller.dispose);
      await expectLater(controller.load('a'), throwsA(isA<LibraryFailure>()));
      status = 200;
      expect(await controller.load('a'), [42]);
      status = 0;
      expect(await repo.load('a'), [42]);
      status = 403;
      await expectLater(repo.load('a'), throwsA(isA<LibraryFailure>()));
      status = 404;
      expect(await repo.load('a'), isNull);
      expect(local, isNull);
    },
  );
}
