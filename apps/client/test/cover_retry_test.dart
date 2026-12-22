import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_thumbnail.dart';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/repositories/rest_cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';

class _CountingCovers implements CoverRepository {
  int loads = 0;

  @override
  Future<Uint8List?> load(String editionId) async {
    loads++;
    throw StateError('Leitura local indisponível');
  }
}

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

  testWidgets('reconstruções do cartão não repetem a busca de capa', (
    tester,
  ) async {
    final repository = _CountingCovers();
    final controller = CoverPreviewsController(repository);
    addTearDown(controller.dispose);

    Future<void> rebuild(int frame) async {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: controller,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 80 + frame.toDouble(),
                height: 120,
                child: CoverThumbnail(editionId: 'book', title: 'Livro'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (var frame = 0; frame < 10; frame++) {
      await rebuild(frame);
    }
    expect(repository.loads, 1);
    controller.invalidate('book');
    await tester.pumpAndSettle();
    expect(repository.loads, 2);
  });
}
