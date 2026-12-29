import 'package:meu_acervo/core/errors/library_failure.dart';
import 'package:meu_acervo/core/network/acervo_api.dart';

class ReadingRemoteDataSource {
  ReadingRemoteDataSource(this._api);
  final AcervoApi _api;

  Future<Map<String, String>> searchWorks(String query) async {
    final result = await _api.request(
      'catalog/editions',
      query: {'q': query},
    ) as Map<String, dynamic>;
    return {
      for (final entry in result['items'] as List<dynamic>)
        entry['workId'] as String: entry['title'] as String,
    };
  }

  Future<Map<String, dynamic>> loadProgress(String workId) async {
    return await _api.request('reading/works/$workId') as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loadPages(
    String day, {
    String? from,
    String? to,
  }) async {
    return await _api.request(
      'reading/pages',
      query: {'day': day, 'from': ?from, 'to': ?to},
    ) as Map<String, dynamic>;
  }

  Future<void> markChapters(
    String workId,
    List<String> chapterIds,
    bool read,
    String day,
  ) async {
    await _api.request(
      'reading/works/$workId/chapters',
      body: {'chapterIds': chapterIds, 'read': read, 'day': day},
    );
  }

  Future<void> markVolume(String volumeId, bool read, String day) async {
    await _api.request(
      'reading/volumes/$volumeId',
      body: {'read': read, 'day': day},
    );
  }

  Future<void> markRange(
    String workId,
    String firstChapterId,
    String lastChapterId,
    bool read,
    String day,
  ) async {
    await _api.request(
      'reading/works/$workId/range',
      body: {
        'firstChapterId': firstChapterId,
        'lastChapterId': lastChapterId,
        'read': read,
        'day': day,
      },
    );
  }

  Future<void> registerManualPages(
    String day,
    int pages,
    bool dailyTotal,
  ) async {
    await _api.request(
      'reading/pages/manual',
      body: {'pages': pages, 'day': day, 'dailyTotal': dailyTotal},
    );
  }

  Future<void> setDailyGoal(int pages) async {
    await _api.request('reading/pages/goal', body: {'pages': pages});
  }

  Future<void> registerReread(
    String chapterId,
    String day,
    bool recorded,
  ) async {
    await _api.request(
      'reading/pages/rereads/$chapterId',
      body: {'day': day, 'recorded': recorded},
    );
  }

  Future<bool> checkPremium() async {
    try {
      final billing =
          await _api.request('billing/status') as Map<String, dynamic>;
      return billing['premium'] == true;
    } on LibraryFailure {
      return false;
    }
  }
}
