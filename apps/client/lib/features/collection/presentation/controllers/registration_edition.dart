import '../../../../core/network/acervo_api.dart';
import '../../../catalog/domain/entities/edition.dart';
import '../../../guest_library/data/guest_library.dart';
import '../../../catalog/domain/entities/category.dart';
import '../../../catalog/domain/isbn.dart';
import '../../../contributions/data/datasources/contributions_remote_datasource.dart';
import '../../../contributions/data/repositories/rest_contributions_repository.dart';
import '../../data/repositories/rest_library_repository.dart';

Future<Edition> resolveRegistrationEdition(
  AcervoApi api,
  GuestCopy book,
  String operation,
) async {
  final isbn = isbn13(book.isbn);
  if (isbn != null) {
    final catalog = RestLibraryRepository(api);
    final alternate = isbn10(isbn);
    for (final code in [isbn, if (alternate != null) alternate]) {
      final found = await catalog.search(code, null, 0);
      final exact = found.items.where((edition) {
        return isbn13(edition.isbn ?? '') == isbn &&
            (book.editionLabel.isEmpty || book.editionLabel == edition.label) &&
            (book.publisher.isEmpty || book.publisher == edition.publisher);
      }).firstOrNull;
      if (exact != null) return exact;
    }
  }
  return RestContributionsRepository(ContributionsRemoteDataSource(api))
      .submitEdition(
        workId: operation,
        editionId: operation,
        title: book.title,
        author: book.author,
        category: Category.book,
        isbn: book.isbn,
        label: book.editionLabel.isEmpty ? 'Edição' : book.editionLabel,
        publisher: book.publisher,
      );
}
