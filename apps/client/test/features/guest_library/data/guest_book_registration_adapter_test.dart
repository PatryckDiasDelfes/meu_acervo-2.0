import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/guest_library/data/guest_book_registration_adapter.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';

void main() {
  group('GuestBookRegistrationAdapter', () {
    const original = GuestCopy(
      id: 'copy-123',
      title: 'Livro de teste',
      author: 'Autoria',
      isbn: '9780000000000',
      location: 'Estante A',
      condition: 'Muito bom',
      inventory: Inventory(
        series: 'Coleção',
        volume: 3,
        total: 12,
        paid: 2590,
        value: 3200,
        date: '2026-12-20',
        source: 'Sebos',
        history: ['Aquisição registrada'],
      ),
    );

    test('maps every visitor field into the neutral contract', () {
      final draft = GuestBookRegistrationAdapter.toDraft(
        book: original,
        destinationId: 'collection-1',
        quantity: 2,
        operationId: 'operation-1',
        metadataOrigin: 'scan',
      );

      expect(draft.title, original.title);
      expect(draft.author, original.author);
      expect(draft.isbn, original.isbn);
      expect(draft.destinationId, 'collection-1');
      expect(draft.shelf, original.location);
      expect(draft.quantity, 2);
      expect(draft.condition, original.condition);
      expect(draft.editingCopyId, original.id);
      expect(draft.operationId, 'operation-1');
      expect(draft.metadataOrigin, 'scan');
      expect(draft.inventory.toJson(), original.inventory.toJson());
    });

    test('round-trips the visitor copy without losing inventory history', () {
      final draft = GuestBookRegistrationAdapter.toDraft(
        book: original,
        destinationId: 'collection-1',
        quantity: 1,
      );

      final restored = GuestBookRegistrationAdapter.toGuestCopy(draft);

      expect(restored.toJson(), original.toJson());
    });

    test('keeps the visitor new-copy empty-id convention', () {
      const draft = BookRegistrationDraft(
        title: 'Novo',
        author: 'Autor',
        isbn: '',
        destinationId: 'collection-1',
        shelf: '',
        quantity: 1,
        condition: '',
        inventory: RegistrationInventory(),
      );

      final copy = GuestBookRegistrationAdapter.toGuestCopy(draft);

      expect(copy.id, isEmpty);
      expect(copy.title, 'Novo');
    });

    test('allows an explicit new identity to override the draft identity', () {
      final draft = GuestBookRegistrationAdapter.toDraft(
        book: original,
        destinationId: 'collection-1',
        quantity: 1,
      );

      final copy = GuestBookRegistrationAdapter.toGuestCopy(
        draft,
        copyId: 'copy-new',
      );

      expect(copy.id, 'copy-new');
    });
  });
}
