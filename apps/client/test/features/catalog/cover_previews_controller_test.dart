import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/domain/repositories/cover_repository.dart';
import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';

class _FakeCoverRepository implements CoverRepository {
  int calls = 0;

  @override
  Future<Uint8List?> load(String editionId) async {
    calls++;
    return Uint8List.fromList([editionId.length]);
  }
}

class _SlowRepository implements CoverRepository {
  int active = 0, peak = 0;
  @override
  Future<Uint8List?> load(String id) async {
    active++;
    if (active > peak) peak = active;
    await Future<void>.delayed(const Duration(milliseconds: 3));
    active--;
    return Uint8List(1);
  }
}

class _SharedCoverRepository implements SharedEditionCoverRepository {
  Uint8List? publishedCover;
  int privateReads = 0;

  @override
  Future<Uint8List?> load(String id) async =>
      await loadPrivate(id) ?? await loadShared(id);

  @override
  Future<Uint8List?> loadPrivate(String id) async {
    privateReads++;
    return null;
  }

  @override
  Future<Uint8List?> loadShared(String id) async => publishedCover;
}

class _CopyCoverRepository extends _SharedCoverRepository
    implements CopyCoverRepository {
  final covers = <String, Uint8List>{};

  @override
  Future<Uint8List?> loadCopy(String copyId) async => covers[copyId];
}

void main() {
  test(
    'capa do exemplar tem precedência sem mudar a capa de outra cópia',
    () async {
      final repository = _CopyCoverRepository()
        ..publishedCover = Uint8List.fromList([1])
        ..covers['a'] = Uint8List.fromList([2]);
      final controller = CoverPreviewsController(repository);
      addTearDown(controller.dispose);

      expect(await controller.thumbnail('edition', null, copyId: 'a'), [2]);
      expect(await controller.thumbnail('edition', null, copyId: 'b'), [1]);
      repository.covers['a'] = Uint8List.fromList([3]);
      controller.invalidate('edition', copyId: 'a');
      expect(await controller.thumbnail('edition', null, copyId: 'a'), [3]);
      expect(await controller.thumbnail('edition', null, copyId: 'b'), [1]);
      expect(await controller.load('edition'), [1]);
    },
  );

  test('reabrir a edição reflete a publicação e a retirada da capa', () async {
    final repository = _SharedCoverRepository();
    final controller = CoverPreviewsController(repository);
    addTearDown(controller.dispose);

    expect(await controller.load('edition'), isNull);
    repository.publishedCover = Uint8List.fromList([1]);
    expect(await controller.load('edition'), orderedEquals([1]));
    repository.publishedCover = null;
    expect(await controller.load('edition'), isNull);
    expect(repository.privateReads, 1);
  });

  test(
    'miniaturas privadas também respeitam o limite de três consultas',
    () async {
      final repo = _SlowRepository();
      final controller = CoverPreviewsController(repo);
      addTearDown(controller.dispose);
      await Future.wait([
        for (var i = 0; i < 9; i++)
          controller.thumbnail('$i', i.isEven ? '9788535914849' : null),
      ]);
      expect(repo.peak, 3);
    },
  );
  test('reutiliza a requisição da mesma edição', () async {
    final repository = _FakeCoverRepository();
    final controller = CoverPreviewsController(repository);
    addTearDown(controller.dispose);

    final first = await controller.load('edition-a');
    final second = await controller.load('edition-a');

    expect(first, orderedEquals([9]));
    expect(second, orderedEquals([9]));
    expect(repository.calls, 1);
  });

  test('invalidação notifica somente a edição correspondente', () {
    final controller = CoverPreviewsController(_FakeCoverRepository());
    addTearDown(controller.dispose);
    final first = controller.revisionFor('edition-a');
    final second = controller.revisionFor('edition-b');

    controller.invalidate('edition-a');

    expect(first.value, 1);
    expect(second.value, 0);
  });

  test('invalidação força uma nova leitura da capa', () async {
    final repository = _FakeCoverRepository();
    final controller = CoverPreviewsController(repository);
    addTearDown(controller.dispose);

    await controller.load('edition-a');
    controller.invalidate('edition-a');
    await controller.load('edition-a');

    expect(repository.calls, 2);
  });
}
