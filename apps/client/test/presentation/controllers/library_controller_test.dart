import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/repositories/library_repository.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

import 'library_controller_test.mocks.dart';

@GenerateMocks([LibraryRepository])
void main() {
  test(
    'cria Meu Acervo com a mesma chave em duas instalações da conta',
    () async {
      final repository = MockLibraryRepository();
      when(repository.acervos()).thenAnswer((_) async => []);
      when(repository.copies(any, null, 0))
          .thenAnswer((_) async => const LibraryPage(items: []));
      final ids = <String>{};
      for (var i = 0; i < 2; i++) {
        final controller = LibraryController(repository, accountId: 'account');
        await controller.loadAcervos();
        expect(controller.selected?.name, 'Meu Acervo');
        ids.add(controller.selected!.id);
        controller.dispose();
      }
      expect(ids, hasLength(1));
      verify(repository.createAcervo(ids.single, 'Meu Acervo')).called(2);
    },
  );

  test('seleciona o primeiro acervo e carrega os exemplares', () async {
    final repository = MockLibraryRepository();
    final controller = LibraryController(repository, accountId: 'account');
    addTearDown(controller.dispose);
    const acervo = Acervo(id: 'acervo', name: 'Estante');
    when(repository.acervos()).thenAnswer((_) async => [acervo]);
    when(repository.copies(acervo.id, null, 0))
        .thenAnswer((_) async => const LibraryPage(items: []));

    await controller.loadAcervos();

    expect(controller.selected, acervo);
    expect(controller.collection?.items, isEmpty);
    verify(repository.copies(acervo.id, null, 0)).called(1);
  });

  test('propaga filtro de estante e ordenação ao repositório remoto', () async {
    final repository = MockLibraryRepository();
    final controller = LibraryController(repository, accountId: 'account');
    addTearDown(controller.dispose);
    const acervo = Acervo(id: 'a', name: 'Estante');
    when(repository.copies(acervo.id, null, 0))
        .thenAnswer((_) async => const LibraryPage(items: []));
    when(
      repository.copies(
        acervo.id,
        null,
        0,
        query: '',
        shelf: 'Estante A',
        descending: true,
      ),
    ).thenAnswer((_) async => const LibraryPage(items: []));

    await controller.select(acervo);
    controller.setBrowseOptions(shelf: 'Estante A', descending: true);
    await controller.loadCopies();

    verify(
      repository.copies(
        acervo.id,
        null,
        0,
        query: '',
        shelf: 'Estante A',
        descending: true,
      ),
    ).called(1);
  });

  test(
    'mantém edições catalográficas distintas mesmo com ISBN igual',
    () async {
      final repository = MockLibraryRepository();
      final controller = LibraryController(repository, accountId: 'account');
      addTearDown(controller.dispose);
      const acervo = Acervo(id: 'a', name: 'Estante');
      Copy copy(String editionId, String copyId) => Copy(
        id: copyId,
        ordinal: 1,
        quantity: 1,
        edition: Edition(
          id: editionId,
          title: 'Mesmo título',
          author: 'Mesma autora',
          isbn: '9780000000000',
          category: Category.book,
          label: 'Edição',
          workId: 'work-same',
        ),
      );
      when(repository.copies('a', null, 0)).thenAnswer(
        (_) async => LibraryPage(
          items: [
            copy('edition-one', 'copy-one'),
            copy('edition-two', 'copy-two'),
          ],
        ),
      );

      await controller.select(acervo);

      expect(controller.visibleGroups, hasLength(2));
      expect(controller.visibleGroups.map((group) => group.single.edition.id), [
        'edition-one',
        'edition-two',
      ]);
    },
  );

  test('paginação reutiliza grupos intactos e acrescenta exemplares à edição certa', () async {
    final repository = MockLibraryRepository();
    final controller = LibraryController(repository, accountId: 'account');
    addTearDown(controller.dispose);
    const acervo = Acervo(id: 'a', name: 'Estante');
    Copy copy(String edition, String id) => Copy(
      id: id,
      ordinal: 1,
      quantity: 1,
      edition: Edition(
        id: edition,
        title: edition,
        category: Category.book,
        label: '1ª',
        workId: edition,
      ),
    );
    when(repository.copies('a', null, 0)).thenAnswer(
      (_) async => LibraryPage(
        items: [copy('a', 'first'), copy('b', 'second')],
        nextOffset: 2,
      ),
    );
    when(repository.copies('a', null, 2)).thenAnswer(
      (_) async =>
          LibraryPage(items: [copy('a', 'third'), copy('c', 'fourth')]),
    );

    await controller.select(acervo);
    final previous = controller.visibleGroups;
    await controller.loadCopies(append: true);

    expect(previous.first.map((copy) => copy.id), ['first']);
    expect(controller.visibleGroups[1], same(previous[1]));
    expect(
      controller.visibleGroups.map(
        (group) => group.map((copy) => copy.id).toList(),
      ),
      [
        ['first', 'third'],
        ['second'],
        ['fourth'],
      ],
    );
  });
}
