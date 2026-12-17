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

void main() {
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
