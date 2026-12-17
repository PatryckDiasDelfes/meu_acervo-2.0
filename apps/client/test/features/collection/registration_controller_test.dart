import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart' show when, verifyNever;
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/registration_controller.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

import '../../presentation/controllers/library_controller_test.mocks.dart';

class _NoNetwork extends Fake implements AcervoApi {}

void main() {
  test('lote encontra ISBN local e interrompe antes da próxima busca ao trocar de acervo', () async {
    final repo = MockLibraryRepository();
    const target = Acervo(id: 'a', name: 'A');
    const isbn = '9780306406157';
    const book = Edition(
      id: '1',
      title: 'Teste',
      workId: 'w',
      category: Category.book,
      label: '1',
      isbn: '978-0-306-40615-7',
    );
    when(repo.search(isbn, null, 0))
        .thenAnswer((_) async => const LibraryPage(items: [book]));
    final library = LibraryController(repo, accountId: 'x')..selected = target;
    addTearDown(library.dispose);
    final controller = RegistrationController(library, target, null);
    final results = <Edition?>[];
    await for (final result in controller.batch(_NoNetwork(), [
      isbn,
      '9780140328721',
    ])) {
      results.add(result.edition);
      library.selected = const Acervo(id: 'b', name: 'B');
    }
    expect(results, [book]);
    verifyNever(repo.search('9780140328721', null, 0));
  });
}
