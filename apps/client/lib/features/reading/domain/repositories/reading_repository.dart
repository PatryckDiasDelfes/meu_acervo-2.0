import 'package:meu_acervo/features/reading/domain/entities/reading.dart';

abstract interface class ReadingRepository {
  Future<Map<String, String>> searchWorks(String query);
  Future<ReadingProgress> loadProgress(String workId);
  Future<ReadingPages> loadPages(String day, {String? from, String? to});
  Future<void> markChapters(
    String workId,
    List<String> chapterIds,
    bool read,
    String day,
  );
  Future<void> markVolume(String volumeId, bool read, String day);
  Future<void> markRange(
    String workId,
    String firstChapterId,
    String lastChapterId,
    bool read,
    String day,
  );
  Future<void> registerManualPages(String day, int pages, bool dailyTotal);
  Future<void> setDailyGoal(int pages);
  Future<void> registerReread(String chapterId, String day, bool recorded);
  Future<bool> checkPremium();
}
