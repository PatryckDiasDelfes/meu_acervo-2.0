import 'package:meu_acervo/core/errors/failure_mapper.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/collection/data/repositories/rest_library_repository.dart';
import 'package:meu_acervo/features/contributions/data/datasources/contributions_remote_datasource.dart';
import 'package:meu_acervo/features/contributions/domain/repositories/contributions_repository.dart';

class RestContributionsRepository implements ContributionsRepository {
  RestContributionsRepository(this._dataSource);
  final ContributionsRemoteDataSource _dataSource;

  @override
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
  }) async {
    try {
      final data = await _dataSource.submitEdition(
        workId: workId,
        editionId: editionId,
        title: title,
        author: author,
        externalCover: externalCover,
        category: category.name,
        label: label,
        publisher: publisher,
        isbn: isbn,
      );
      return RestLibraryRepository.decodeEdition(data);
    } catch (e) {
      throw mapError(e);
    }
  }

  @override
  Future<void> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required Category category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    try {
      await _dataSource.submitCorrection(
        workId: workId,
        editionId: editionId,
        title: title,
        category: category.name,
        label: label,
        publisher: publisher,
        isbn: isbn,
      );
    } catch (e) {
      throw mapError(e);
    }
  }
}
