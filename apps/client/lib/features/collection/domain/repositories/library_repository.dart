import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/domain/entities/acervo.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/shared/domain/library_page.dart';

abstract interface class LibraryRepository {
  Future<LibraryPage<Edition>> search(
    String query,
    Category? category,
    int offset,
  );
  Future<List<Acervo>> acervos();
  Future<void> createAcervo(String id, String name);
  Future<LibraryPage<Copy>> copies(
    String acervoId,
    Category? category,
    int offset, {
    String query = "",
    String? editionId,
    String? shelf,
    bool descending = false,
  });
  Future<void> move(String source, String copy, String destination);
  Future<void> registerCopies(
    String acervoId,
    String id,
    String editionId,
    int quantity, {
    String? initialShelf,
  });
}
