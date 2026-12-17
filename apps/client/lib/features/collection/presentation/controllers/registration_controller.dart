import '../../../catalog/data/book_lookup.dart';

import 'package:uuid/uuid.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/data/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

class RegistrationController {
  RegistrationController(this.library, this.target, this.store);
  final LibraryController library;
  final Acervo target;
  final AcervoApi? store;
  bool get active => !library.isDisposed && library.selected?.id == target.id;
  Stream<({String isbn, Edition? edition, ExternalEdition? suggestion})> batch(
    AcervoApi api,
    Iterable<String> codes,
  ) async* {
    for (final isbn in codes) {
      if (!active) return;
      final page = await library.repository.search(isbn, null, 0);
      final edition = page.items
          .where((e) => validIsbn(e.isbn ?? '') == isbn)
          .firstOrNull;
      ExternalEdition? suggestion;
      if (edition == null && active) {
        try {
          suggestion = await ExternalEdition.lookup(api, isbn);
        } on LibraryFailure catch (e) {
          if (e.statusCode != 503) rethrow;
        }
      }
      if (!active) return;
      yield (isbn: isbn, edition: edition, suggestion: suggestion);
    }
  }

  Future<({bool duplicate, Map<String, String> options, String id})> prepare(
    Edition edition,
  ) async {
    final duplicate = (await library.editionCopies(
      target,
      edition,
      firstOnly: true,
    )).isNotEmpty;
    final options = <String, String>{};
    final db = store;
    if (db != null && active) {
      final rows =
          await db.request('collection/acervos/${target.id}/shelves') as List;
      for (final row in rows) {
        options[row['id']] = row['name'];
      }
    }
    return (duplicate: duplicate, options: options, id: const Uuid().v4());
  }

  Future<void> submit(String id, Edition edition, int quantity, String shelf) {
    if (!active) throw const LibraryFailure('O acervo selecionado mudou.');
    return library.register(
      target,
      id,
      edition,
      quantity,
      initialShelf: shelf.isEmpty ? null : shelf,
    );
  }
}
