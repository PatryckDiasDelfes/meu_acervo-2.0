import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/authenticated_book_registration_adapter.dart';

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

  BookRegistrationDraft draft({
    String shelf = 'Estante A',
    int quantity = 2,
    String? editingCopyId,
    Uint8List? coverBytes,
    List<String> history = const ['Compra registrada'],
    String? operationId = 'stable-operation',
  }) => BookRegistrationDraft(
    title: 'Livro de teste',
    author: 'Autoria',
    isbn: '9780000000000',
    destinationId: 'collection-1',
    shelf: shelf,
    quantity: quantity,
    condition: 'Muito bom',
    inventory: RegistrationInventory(
      series: 'Coleção',
      volume: 2,
      total: 10,
      paid: 2590,
      value: 3200,
      date: '2026-12-20',
      source: 'Sebo',
      history: history,
    ),
    coverBytes: coverBytes,
    editingCopyId: editingCopyId,
    operationId: operationId,
    metadataOrigin: 'scan',
  );

  group('AuthenticatedBookRegistrationAdapter', () {
    test('maps registration and all per-copy metadata without persistence', () {
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: draft(coverBytes: Uint8List.fromList([1, 2, 3])),
        edition: edition,
        shelfOptions: const {'shelf-1': 'Estante A'},
        registrationId: 'fallback-id',
      );

      expect(plan.collectionId, 'collection-1');
      expect(plan.edition.id, edition.id);
      expect(plan.registrationId, 'stable-operation');
      expect(plan.quantity, 2);
      expect(plan.shelfId, 'shelf-1');
      expect(plan.copyMetadata.copyId, isNull);
      expect(plan.copyMetadata.condition, 'Muito bom');
      expect(plan.copyMetadata.inventory.series, 'Coleção');
      expect(plan.copyMetadata.inventory.volume, 2);
      expect(plan.copyMetadata.inventory.total, 10);
      expect(plan.copyMetadata.inventory.paid, 2590);
      expect(plan.copyMetadata.inventory.value, 3200);
      expect(plan.copyMetadata.inventory.date, '2026-12-20');
      expect(plan.copyMetadata.inventory.source, 'Sebo');
      expect(plan.copyMetadata.inventory.history, ['Compra registrada']);
      expect(plan.coverBytes, [1, 2, 3]);
      expect(plan.metadataOrigin, 'scan');
      expect(plan.isEditing, isFalse);
    });

    test('preserves entered bibliography and flags catalog mismatch', () {
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: BookRegistrationDraft(
          title: 'Título digitado',
          author: 'Autor digitado',
          isbn: '9781111111111',
          destinationId: 'collection-1',
          shelf: '',
          quantity: 1,
          condition: '',
          inventory: const RegistrationInventory(),
        ),
        edition: edition,
        shelfOptions: const {},
        registrationId: 'registration-1',
      );

      expect(plan.bibliography.title, 'Título digitado');
      expect(plan.bibliography.author, 'Autor digitado');
      expect(plan.bibliography.isbn, '9781111111111');
      expect(plan.requiresBibliographicReview, isTrue);
    });

    test('allows an explicitly reviewed bibliography mismatch', () {
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: BookRegistrationDraft(
          title: 'Título digitado',
          author: 'Autoria',
          isbn: '9780000000000',
          destinationId: 'collection-1',
          shelf: '',
          quantity: 1,
          condition: '',
          inventory: const RegistrationInventory(),
          bibliographicReviewApproved: true,
        ),
        edition: edition,
        shelfOptions: const {},
        registrationId: 'registration-1',
      );

      expect(plan.requiresBibliographicReview, isFalse);
      expect(plan.bibliographicReviewApproved, isTrue);
      expect(plan.bibliography.title, 'Título digitado');
    });

    test('allows registration without a shelf', () {
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: draft(shelf: ''),
        edition: edition,
        shelfOptions: const {},
        registrationId: 'registration-1',
      );

      expect(plan.shelfId, isNull);
    });

    test('rejects a shelf that does not belong to the destination', () {
      expect(
        () => AuthenticatedBookRegistrationAdapter.prepare(
          draft: draft(shelf: 'Estante de outro acervo'),
          edition: edition,
          shelfOptions: const {'shelf-1': 'Estante A'},
          registrationId: 'registration-1',
        ),
        throwsA(isA<LibraryFailure>()),
      );
    });

    test('rejects ambiguous shelf names', () {
      expect(
        () => AuthenticatedBookRegistrationAdapter.prepare(
          draft: draft(),
          edition: edition,
          shelfOptions: const {
            'shelf-1': 'Estante A',
            'shelf-2': 'Estante A',
          },
          registrationId: 'registration-1',
        ),
        throwsA(isA<LibraryFailure>()),
      );
    });

    test('preserves a single-copy editing identity', () {
      final plan = AuthenticatedBookRegistrationAdapter.prepare(
        draft: draft(quantity: 1, editingCopyId: 'copy-9'),
        edition: edition,
        shelfOptions: const {'shelf-1': 'Estante A'},
        registrationId: 'registration-1',
      );

      expect(plan.isEditing, isTrue);
      expect(plan.copyMetadata.copyId, 'copy-9');
      expect(plan.quantity, 1);
    });

    test('rejects editing more than one physical copy at a time', () {
      expect(
        () => AuthenticatedBookRegistrationAdapter.prepare(
          draft: draft(quantity: 2, editingCopyId: 'copy-9'),
          edition: edition,
          shelfOptions: const {'shelf-1': 'Estante A'},
          registrationId: 'registration-1',
        ),
        throwsA(isA<LibraryFailure>()),
      );
    });

    test('rejects invalid quantity and missing operation identity', () {
      expect(
        () => AuthenticatedBookRegistrationAdapter.prepare(
          draft: draft(quantity: 0),
          edition: edition,
          shelfOptions: const {},
          registrationId: 'registration-1',
        ),
        throwsA(isA<LibraryFailure>()),
      );
      expect(
        () => AuthenticatedBookRegistrationAdapter.prepare(
          draft: draft(operationId: null),
          edition: edition,
          shelfOptions: const {},
          registrationId: ' ',
        ),
        throwsA(isA<LibraryFailure>()),
      );
    });
  });
}
