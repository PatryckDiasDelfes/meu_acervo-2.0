import 'dart:typed_data';

import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/book_registration_policy.dart';
import 'package:meu_acervo/features/catalog/domain/entities/book_registration_draft.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

/// Prepared authenticated registration data.
///
/// This is deliberately a plan, not a persistence operation. The current
/// authenticated API creates copies first and stores per-copy inventory in a
/// separate command; orchestration must therefore handle partial failures
/// explicitly before this plan can be executed.
class AuthenticatedRegistrationPlan {
  const AuthenticatedRegistrationPlan({
    required this.collectionId,
    required this.edition,
    required this.bibliography,
    required this.registrationId,
    required this.quantity,
    required this.shelfId,
    required this.copyMetadata,
    required this.coverBytes,
    required this.metadataOrigin,
    required this.bibliographicReviewApproved,
  });

  final String collectionId;
  final Edition edition;
  final AuthenticatedRegistrationBibliography bibliography;

  /// True when the entered bibliographic identity differs from the selected
  /// catalog edition and needs an explicit review before persistence.
  bool get requiresBibliographicReview =>
      bibliography.differsFrom(edition) && !bibliographicReviewApproved;

  /// Stable registration identity used by the existing registrations route.
  final String registrationId;
  final int quantity;

  /// Authenticated shelf identity. Null means no shelf was selected.
  final String? shelfId;

  /// Metadata to be applied to each physical copy after registration.
  final AuthenticatedCopyMetadata copyMetadata;

  /// Cover bytes belong to the edition, not to an individual copy.
  final Uint8List? coverBytes;

  /// Informational source; it does not rewrite an existing catalog edition.
  final String metadataOrigin;
  final bool bibliographicReviewApproved;

  bool get isEditing => copyMetadata.copyId != null;
}

class AuthenticatedRegistrationBibliography {
  const AuthenticatedRegistrationBibliography({
    required this.title,
    required this.author,
    required this.isbn,
  });

  final String title;
  final String author;
  final String isbn;

  bool differsFrom(Edition edition) {
    bool differs(String entered, String? catalog) =>
        entered.trim().isNotEmpty &&
        entered.trim().toLowerCase() != (catalog ?? '').trim().toLowerCase();
    return differs(title, edition.title) ||
        differs(author, edition.author) ||
        differs(isbn, edition.isbn);
  }
}

class AuthenticatedCopyMetadata {
  const AuthenticatedCopyMetadata({
    required this.condition,
    required this.inventory,
    this.copyId,
  });

  /// Non-null only when editing one existing physical copy.
  final String? copyId;
  final String condition;
  final RegistrationInventory inventory;
}

/// Maps the neutral registration contract to the authenticated model.
///
/// The adapter does not import visitor persistence, access the account vault,
/// issue API commands, or mutate catalog/collection state.
class AuthenticatedBookRegistrationAdapter {
  const AuthenticatedBookRegistrationAdapter._();

  static AuthenticatedRegistrationPlan prepare({
    required BookRegistrationDraft draft,
    required Edition edition,
    required Map<String, String> shelfOptions,
    required String registrationId,
  }) {
    if (draft.destinationId.trim().isEmpty) {
      throw const LibraryFailure('Escolha um acervo de destino.');
    }
    final effectiveRegistrationId = draft.operationId ?? registrationId;
    if (effectiveRegistrationId.trim().isEmpty) {
      throw const LibraryFailure('Identificador de cadastro inválido.');
    }
    final quantityError = BookRegistrationPolicy.validateQuantity(
      draft.quantity.toString(),
    );
    if (quantityError != null) throw LibraryFailure(quantityError);
    if (draft.isEditing && draft.quantity != 1) {
      throw const LibraryFailure(
        'A edição deve alterar somente um exemplar por vez.',
      );
    }

    final shelfId = _resolveShelf(draft.shelf, shelfOptions);
    return AuthenticatedRegistrationPlan(
      collectionId: draft.destinationId,
      edition: edition,
      bibliography: AuthenticatedRegistrationBibliography(
        title: draft.title,
        author: draft.author,
        isbn: draft.isbn,
      ),
      registrationId: effectiveRegistrationId,
      quantity: draft.quantity,
      shelfId: shelfId,
      copyMetadata: AuthenticatedCopyMetadata(
        copyId: draft.editingCopyId,
        condition: draft.condition,
        inventory: RegistrationInventory(
          series: draft.inventory.series,
          volume: draft.inventory.volume,
          total: draft.inventory.total,
          paid: draft.inventory.paid,
          value: draft.inventory.value,
          date: draft.inventory.date,
          source: draft.inventory.source,
          history: List<String>.unmodifiable(draft.inventory.history),
        ),
      ),
      coverBytes: draft.coverBytes == null
          ? null
          : Uint8List.fromList(draft.coverBytes!),
      metadataOrigin: draft.metadataOrigin,
      bibliographicReviewApproved: draft.bibliographicReviewApproved,
    );
  }

  static String? _resolveShelf(
    String shelfName,
    Map<String, String> shelfOptions,
  ) {
    final normalized = shelfName.trim();
    if (normalized.isEmpty) return null;
    final matches = shelfOptions.entries
        .where((entry) => entry.value.trim() == normalized)
        .toList(growable: false);
    if (matches.length == 1) return matches.single.key;
    if (matches.length > 1) {
      throw const LibraryFailure(
        'Há estantes com o mesmo nome. Selecione uma estante identificada.',
      );
    }
    throw const LibraryFailure(
      'A estante selecionada não pertence ao acervo de destino.',
    );
  }
}
