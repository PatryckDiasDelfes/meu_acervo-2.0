import '../../domain/repositories/contribution_queue_repository.dart';

import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

class ContributionsRemoteDataSource implements ContributionQueueRepository {
  ContributionsRemoteDataSource(this._api);
  final AcervoApi _api;

  Future<Map<String, dynamic>> submitEdition({
    required String workId,
    required String editionId,
    required String title,
    String subtitle = '',
    String author = '',
    bool externalCover = false,
    required String category,
    required String label,
    required String publisher,
    required String isbn,
    EditorialFormat? editorialFormat,
    String editorialFormatLabel = '',
    String volumeNumber = '',
    int? originalVolumeStart,
    int? originalVolumeEnd,
  }) async {
    return await _api.request(
      'catalog/contributions/$workId',
      body: {
        'editionId': editionId,
        'title': title,
        if (subtitle.trim().isNotEmpty) 'subtitle': subtitle.trim(),
        'author': author,
        'externalCover': externalCover,
        'category': category,
        'label': label,
        'publisher': publisher,
        'isbn': isbn,
        if (editorialFormat != null)
          'editorialFormat': _formatName(editorialFormat),
        if (editorialFormatLabel.trim().isNotEmpty)
          'editorialFormatLabel': editorialFormatLabel.trim(),
        if (volumeNumber.trim().isNotEmpty) 'volumeNumber': volumeNumber.trim(),
        'originalVolumeStart': originalVolumeStart,
        'originalVolumeEnd': originalVolumeEnd,
      },
    ) as Map<String, dynamic>;
  }

  String _formatName(EditorialFormat value) => switch (value) {
    EditorialFormat.standard => 'standard',
    EditorialFormat.twoInOne => 'two_in_one',
    EditorialFormat.threeInOne => 'three_in_one',
    EditorialFormat.omnibus => 'omnibus',
    EditorialFormat.remix => 'remix',
    EditorialFormat.special => 'special',
    EditorialFormat.box => 'box',
    EditorialFormat.other => 'other',
  };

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

  @override
  Future<ContributionQueue> queue({
    required bool moderating,
    String? work,
    String? correction,
    String? decision,
  }) async {
    if (work != null && decision != null) {
      await _api.request(
        'catalog/contributions/$work/review',
        body: {'status': decision},
      );
    }
    if (correction != null && decision != null) {
      await _api.request(
        'catalog/contributions/corrections/$correction/review',
        body: {'status': decision},
      );
    }
    final suffix = moderating ? '/moderation' : '';
    final results = await Future.wait([
      _api.request('catalog/contributions$suffix'),
      _api.request('catalog/contributions$suffix/corrections'),
    ]);
    return (
      rows: results.first as List<dynamic>,
      corrections: results.last as List<dynamic>,
    );
  }
}
