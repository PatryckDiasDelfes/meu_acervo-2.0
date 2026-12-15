import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/collection/domain/reconciliation/'
    'reconciliation_plan.dart';

void main() {
  const local = ReconciliationCopy(
    id: 'local-1',
    editionId: 'edition-a',
    isbn: '978-85-0000-000-1',
    title: 'Livro',
    author: 'Autora',
  );

  group('planGuestReconciliation', () {
    test('requires an authenticated owner UUID', () {
      expect(
        () => planGuestReconciliation(
          ownerId: ' ',
          localCopies: const [local],
          accountCopies: const [],
          importedOrigins: const {},
        ),
        throwsArgumentError,
      );
    });

    test('recognizes only a valid origin mapping as already imported', () {
      final plan = planGuestReconciliation(
        ownerId: 'owner-a',
        localCopies: const [local],
        accountCopies: const [
          ReconciliationCopy(
            id: 'remote-1',
            editionId: 'edition-a',
            title: 'Livro',
          ),
        ],
        importedOrigins: const {'local-1': 'remote-1'},
      );

      expect(plan.alreadyImported, 1);
      expect(plan.newCopies, 0);
      expect(plan.decisions.single.remoteCopyId, 'remote-1');
    });

    test(
      'flags a broken origin mapping instead of silently importing again',
      () {
        final plan = planGuestReconciliation(
          ownerId: 'owner-a',
          localCopies: const [local],
          accountCopies: const [],
          importedOrigins: const {'local-1': 'missing-remote'},
        );

        expect(plan.originConflicts, 1);
        expect(plan.alreadyImported, 0);
      },
    );

    test('same ISBN is a review candidate, never an automatic duplicate', () {
      final plan = planGuestReconciliation(
        ownerId: 'owner-a',
        localCopies: const [local],
        accountCopies: const [
          ReconciliationCopy(
            id: 'remote-1',
            editionId: 'different-edition-id',
            isbn: '9788500000001',
            title: 'Livro',
            author: 'Autora',
          ),
        ],
        importedOrigins: const {},
      );

      expect(plan.needsReview, 1);
      expect(plan.alreadyImported, 0);
      expect(
        plan.decisions.single.candidates.single.reason,
        ReconciliationMatchReason.isbn,
      );
    });

    test(
      'two local physical copies of the same edition remain two decisions',
      () {
        final plan = planGuestReconciliation(
          ownerId: 'owner-a',
          localCopies: const [
            local,
            ReconciliationCopy(
              id: 'local-2',
              editionId: 'edition-a',
              isbn: '9788500000001',
              title: 'Livro',
              author: 'Autora',
            ),
          ],
          accountCopies: const [],
          importedOrigins: const {},
        );

        expect(plan.decisions, hasLength(2));
        expect(plan.newCopies, 2);
        expect(
          plan.decisions.map((item) => item.localCopyId).toSet(),
          {'local-1', 'local-2'},
        );
      },
    );

    test('uses edition identity as a candidate when ISBN is unavailable', () {
      final plan = planGuestReconciliation(
        ownerId: 'owner-a',
        localCopies: const [
          ReconciliationCopy(
            id: 'local-1',
            editionId: 'edition-a',
            title: 'Livro',
          ),
        ],
        accountCopies: const [
          ReconciliationCopy(
            id: 'remote-1',
            editionId: 'edition-a',
            title: 'Outro título cadastrado',
          ),
        ],
        importedOrigins: const {},
      );

      expect(plan.needsReview, 1);
      expect(
        plan.decisions.single.candidates.single.reason,
        ReconciliationMatchReason.editionId,
      );
    });

    test('rejects repeated IDs in either snapshot', () {
      expect(
        () => planGuestReconciliation(
          ownerId: 'owner-a',
          localCopies: const [local, local],
          accountCopies: const [],
          importedOrigins: const {},
        ),
        throwsArgumentError,
      );
      expect(
        () => planGuestReconciliation(
          ownerId: 'owner-a',
          localCopies: const [local],
          accountCopies: const [
            ReconciliationCopy(id: 'remote', editionId: 'a', title: 'A'),
            ReconciliationCopy(id: 'remote', editionId: 'b', title: 'B'),
          ],
          importedOrigins: const {},
        ),
        throwsArgumentError,
      );
    });
  });
}
