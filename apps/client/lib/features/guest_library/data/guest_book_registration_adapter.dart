import 'dart:typed_data';

import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';

import 'guest_library.dart';
import 'inventory.dart';

/// Translation boundary between the visitor's established storage model and
/// the persistence-neutral registration contract.
///
/// This adapter intentionally does not read or write Hive. GuestLibrary
/// remains the sole owner of visitor persistence and its existing semantics.
class GuestBookRegistrationAdapter {
  const GuestBookRegistrationAdapter._();

  static BookRegistrationDraft toDraft({
    required GuestCopy book,
    required String destinationId,
    required int quantity,
    Uint8List? coverBytes,
    String? operationId,
    String metadataOrigin = 'manual',
  }) => BookRegistrationDraft(
    title: book.title,
    author: book.author,
    isbn: book.isbn,
    destinationId: destinationId,
    shelf: book.location,
    quantity: quantity,
    condition: book.condition,
    inventory: _inventoryToDraft(book.inventory),
    coverBytes: coverBytes,
    editingCopyId: book.id.isEmpty ? null : book.id,
    operationId: operationId,
    metadataOrigin: metadataOrigin,
  );

  /// Converts a registration draft back to the visitor's existing book value.
  ///
  /// An explicit [copyId] wins; otherwise an editing draft preserves its
  /// original copy identity. New registrations keep the visitor's historical
  /// empty-id convention so GuestLibrary.save continues generating IDs.
  static GuestCopy toGuestCopy(
    BookRegistrationDraft draft, {
    String? copyId,
  }) => GuestCopy(
    id: copyId ?? draft.editingCopyId ?? '',
    title: draft.title,
    author: draft.author,
    isbn: draft.isbn,
    location: draft.shelf,
    condition: draft.condition,
    inventory: _inventoryFromDraft(draft.inventory),
  );

  static RegistrationInventory _inventoryToDraft(Inventory value) =>
      RegistrationInventory(
        series: value.series,
        volume: value.volume,
        total: value.total,
        paid: value.paid,
        value: value.value,
        date: value.date,
        source: value.source,
        history: List<String>.unmodifiable(value.history),
      );

  static Inventory _inventoryFromDraft(RegistrationInventory value) =>
      Inventory(
        series: value.series,
        volume: value.volume,
        total: value.total,
        paid: value.paid,
        value: value.value,
        date: value.date,
        source: value.source,
        history: List<String>.unmodifiable(value.history),
      );
}
