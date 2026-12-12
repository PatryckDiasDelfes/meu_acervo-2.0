import 'package:meu_acervo/core/network/acervo_api.dart';

class ContributionsRemoteDataSource {
  ContributionsRemoteDataSource(this._api);
  final AcervoApi _api;

  Future<Map<String, dynamic>> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    String author = "",
    bool externalCover = false,
    required String category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    return await _api.request(
      'catalog/contributions/$workId',
      body: {
        'editionId': editionId,
        'title': title,
        'author': author,
        'externalCover': externalCover,
        'category': category,
        'label': label,
        'publisher': publisher,
        'isbn': isbn,
      },
    ) as Map<String, dynamic>;
  }

  Future<void> submitCorrection({
    required String workId,
    required String editionId,
    required String title,
    required String category,
    required String label,
    required String publisher,
    required String isbn,
  }) async {
    await _api.request(
      'catalog/contributions/corrections/$workId',
      body: {
        'editionId': editionId,
        'title': title,
        'category': category,
        'label': label,
        'publisher': publisher,
        'isbn': isbn,
      },
    );
  }
}
