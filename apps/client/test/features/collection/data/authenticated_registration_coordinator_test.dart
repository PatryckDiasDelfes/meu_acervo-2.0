import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';
import 'package:meu_acervo/features/collection/data/authenticated_registration_coordinator.dart';

void main() {
  const edition = Edition(
    id: 'edition-1',
    title: 'Livro de teste',
    workId: 'work-1',
    category: Category.book,
    label: 'Edição comum',
    author: 'Autoria',
    isbn: '9780000000000',
  );

  AuthenticatedRegistrationPlan makePlan({
    int quantity = 2,
    String? editingCopyId,
    Uint8List? cover,
    String title = 'Livro de teste',
  }) => AuthenticatedBookRegistrationAdapter.prepare(
    draft: BookRegistrationDraft(
      title: title,
      author: 'Autoria',
      isbn: '9780000000000',
      destinationId: 'collection-1',
      shelf: '',
      quantity: quantity,
      condition: 'Muito bom',
      inventory: const RegistrationInventory(
        series: 'Coleção',
        volume: 2,
        total: 10,
        paid: 2590,
        value: 3200,
        date: '2026-12-20',
        source: 'Sebo',
        history: ['Compra registrada'],
      ),
      coverBytes: cover,
      editingCopyId: editingCopyId,
      operationId: 'registration-1',
    ),
    edition: edition,
    shelfOptions: const {},
    registrationId: 'fallback-registration',
  );

  group('AuthenticatedRegistrationCoordinator', () {
    test(
      'registers once and persists metadata for every physical copy',
      () async {
        final calls = <String>[];
        final operationIds = <String>[];
        Uint8List? savedCover;
        final coordinator = AuthenticatedRegistrationCoordinator(
          registerCopies: (plan) async {
            calls.add('register:${plan.registrationId}');
            return ['copy-1', 'copy-2'];
          },
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async {
                calls.add('inventory:$copyId');
                operationIds.add(operationId);
                expect(collectionId, 'collection-1');
                expect(condition, 'Muito bom');
                expect(plan.copyMetadata.inventory.history, [
                  'Compra registrada',
                ]);
                return const AuthenticatedInventoryReceipt(
                  historyPersisted: true,
                );
              },
          saveCover: (editionId, bytes) async {
            calls.add('cover:$editionId');
            savedCover = bytes;
          },
        );

        final result = await coordinator.execute(
          makePlan(cover: Uint8List.fromList([1, 2, 3])),
        );

        expect(calls, [
          'register:registration-1',
          'inventory:copy-1',
          'inventory:copy-2',
          'cover:edition-1',
        ]);
        expect(operationIds.toSet(), hasLength(2));
        expect(result.copyIds, ['copy-1', 'copy-2']);
        expect(result.inventoryCopyIds, ['copy-1', 'copy-2']);
        expect(result.coverSaved, isTrue);
        expect(savedCover, [1, 2, 3]);
      },
    );

    test('edits one existing copy without creating a registration', () async {
      var registerCalls = 0;
      final inventoryCalls = <String>[];
      final coordinator = AuthenticatedRegistrationCoordinator(
        registerCopies: (_) async {
          registerCalls++;
          return ['unexpected'];
        },
        saveInventory:
            ({
              required collectionId,
              required copyId,
              required operationId,
              required condition,
              required plan,
            }) async {
              inventoryCalls.add(copyId);
              return const AuthenticatedInventoryReceipt(
                historyPersisted: true,
              );
            },
        saveCover: (_, _) async {},
      );

      final result = await coordinator.execute(
        makePlan(quantity: 1, editingCopyId: 'copy-existing'),
      );

      expect(registerCalls, 0);
      expect(inventoryCalls, ['copy-existing']);
      expect(result.copyIds, ['copy-existing']);
    });

    test(
      'rejects bibliography mismatch before any durable operation',
      () async {
        var called = false;
        final coordinator = AuthenticatedRegistrationCoordinator(
          registerCopies: (_) async {
            called = true;
            return ['copy-1', 'copy-2'];
          },
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async =>
                  const AuthenticatedInventoryReceipt(historyPersisted: true),
          saveCover: (_, _) async {},
        );

        expect(
          () => coordinator.execute(makePlan(title: 'Outro título')),
          throwsA(isA<LibraryFailure>()),
        );
        expect(called, isFalse);
      },
    );

    test(
      'reports partial inventory progress and deterministic retry identity',
      () async {
        final firstAttemptIds = <String>[];
        var shouldFail = true;
        final coordinator = AuthenticatedRegistrationCoordinator(
          registerCopies: (_) async => ['copy-1', 'copy-2'],
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async {
                firstAttemptIds.add(operationId);
                if (copyId == 'copy-2' && shouldFail) {
                  throw StateError('temporary failure');
                }
                return const AuthenticatedInventoryReceipt(
                  historyPersisted: true,
                );
              },
          saveCover: (_, _) async {},
        );

        AuthenticatedRegistrationFailure? failure;
        try {
          await coordinator.execute(makePlan());
        } on AuthenticatedRegistrationFailure catch (error) {
          failure = error;
        }
        expect(failure, isNotNull);
        expect(failure!.stage, AuthenticatedRegistrationStage.inventory);
        expect(failure.registrationId, 'registration-1');
        expect(failure.copyIds, ['copy-1', 'copy-2']);
        expect(failure.completedInventoryCopyIds, ['copy-1']);

        shouldFail = false;
        final retryIds = <String>[];
        final retry = AuthenticatedRegistrationCoordinator(
          registerCopies: (_) async => ['copy-1', 'copy-2'],
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async {
                retryIds.add(operationId);
                return const AuthenticatedInventoryReceipt(
                  historyPersisted: true,
                );
              },
          saveCover: (_, _) async {},
        );
        await retry.execute(makePlan());

        expect(retryIds, firstAttemptIds);
      },
    );

    test(
      'reports cover failure after all copies have durable inventory',
      () async {
        final coordinator = AuthenticatedRegistrationCoordinator(
          registerCopies: (_) async => ['copy-1', 'copy-2'],
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async =>
                  const AuthenticatedInventoryReceipt(historyPersisted: true),
          saveCover: (_, _) async => throw StateError('cover unavailable'),
        );

        await expectLater(
          coordinator.execute(makePlan(cover: Uint8List.fromList([9]))),
          throwsA(
            isA<AuthenticatedRegistrationFailure>()
                .having(
                  (e) => e.stage,
                  'stage',
                  AuthenticatedRegistrationStage.cover,
                )
                .having((e) => e.completedInventoryCopyIds, 'completed', [
                  'copy-1',
                  'copy-2',
                ]),
          ),
        );
      },
    );

    test(
      'does not report inventory complete when legacy history was dropped',
      () async {
        final coordinator = AuthenticatedRegistrationCoordinator(
          registerCopies: (_) async => ['copy-1', 'copy-2'],
          saveInventory:
              ({
                required collectionId,
                required copyId,
                required operationId,
                required condition,
                required plan,
              }) async =>
                  const AuthenticatedInventoryReceipt(historyPersisted: false),
          saveCover: (_, _) async {},
        );

        await expectLater(
          coordinator.execute(makePlan()),
          throwsA(
            isA<AuthenticatedRegistrationFailure>()
                .having(
                  (e) => e.stage,
                  'stage',
                  AuthenticatedRegistrationStage.inventory,
                )
                .having(
                  (e) => e.completedInventoryCopyIds,
                  'completed',
                  isEmpty,
                )
                .having((e) => e.cause, 'cause', isA<LibraryFailure>()),
          ),
        );
      },
    );

    test('rejects inconsistent copy receipt before inventory writes', () async {
      var inventoryCalled = false;
      final coordinator = AuthenticatedRegistrationCoordinator(
        registerCopies: (_) async => ['copy-1'],
        saveInventory:
            ({
              required collectionId,
              required copyId,
              required operationId,
              required condition,
              required plan,
            }) async {
              inventoryCalled = true;
              return const AuthenticatedInventoryReceipt(
                historyPersisted: true,
              );
            },
        saveCover: (_, _) async {},
      );

      await expectLater(
        coordinator.execute(makePlan()),
        throwsA(isA<AuthenticatedRegistrationFailure>()),
      );
      expect(inventoryCalled, isFalse);
    });
  });
}
