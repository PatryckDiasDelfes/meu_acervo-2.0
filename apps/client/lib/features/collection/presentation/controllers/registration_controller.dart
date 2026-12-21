import '../../../catalog/domain/isbn.dart';

import 'package:uuid/uuid.dart';
import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/features/catalog/domain/entities/external_edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

class RegistrationController {
  RegistrationController(this.library, this.target, {this.loadShelves});
  final LibraryController library;
  final Acervo target;
  final Future<Map<String, String>> Function()? loadShelves;
  bool get active => !library.isDisposed && library.selected?.id == target.id;
  Stream<({String isbn, Edition? edition, ExternalEdition? suggestion})> batch(
    Iterable<String> codes, {
    required Future<ExternalEdition?> Function(String) lookup,
  }) async* {
    for (final isbn in codes) {
      if (!active) return;
      final page = await library.repository.search(isbn, null, 0);
      final edition = page.items
          .where((e) => validIsbn(e.isbn ?? '') == isbn)
          .firstOrNull;
      ExternalEdition? suggestion;
      if (edition == null && active) {
        try {
          suggestion = await lookup(isbn);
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
    final shelves = loadShelves;
    final options = shelves != null && active
        ? await shelves()
        : <String, String>{};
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
