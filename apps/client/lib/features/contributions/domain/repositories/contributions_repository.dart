import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

abstract interface class ContributionsRepository {
  Future<Edition> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    String author = "",
    bool externalCover = false,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  });

  Future<void> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  });
}
