/// Métricas locais derivadas dos livros importados na biblioteca EPUB.
class EpubLibraryStatistics {
  const EpubLibraryStatistics({
    required this.totalBooks,
    required this.finishedBooks,
    required this.readingBooks,
    required this.unreadBooks,
    required this.averageProgress,
    required this.totalAnnotations,
    required this.totalBookmarks,
  });

  final int totalBooks;
  final int finishedBooks;
  final int readingBooks;
  final int unreadBooks;
  final double averageProgress;
  final int totalAnnotations;
  final int totalBookmarks;

  int get totalSavedReferences => totalAnnotations + totalBookmarks;

  factory EpubLibraryStatistics.fromBooks(Iterable<dynamic> values) {
    var total = 0;
    var finished = 0;
    var reading = 0;
    var unread = 0;
    var progressSum = 0.0;
    var annotations = 0;
    var bookmarks = 0;

    for (final value in values) {
      if (value is! Map ||
          (value['bytes'] is! List && value['storagePath'] is! String)) {
        continue;
      }
      total++;
      final active =
          value['sha256'] != null && value['foliateHash'] == value['sha256'];
      final rawProgress = active ? value['foliateProgress'] : value['progress'];
      final progress = rawProgress is num
          ? rawProgress.toDouble().clamp(0.0, 1.0).toDouble()
          : 0.0;
      progressSum += progress;
      final isFinished =
          value['finished'] == true ||
          (value['finished'] == null && progress >= 1);
      if (isFinished) {
        finished++;
      } else if (progress > 0 ||
          value['cfi'] is String && (value['cfi'] as String).isNotEmpty) {
        reading++;
      } else {
        unread++;
      }
      final state = value['foliateState'];
      annotations += _validEntries(
        state is Map &&
                value['foliateStateHash'] == value['sha256'] &&
                state['legacyImported'] == true
            ? state['marks']
            : value['annotations'],
      );
      bookmarks +=
          state is Map &&
              value['foliateStateHash'] == value['sha256'] &&
              state['bookmarks'] is List
          ? (state['bookmarks'] as List).length
          : _validEntries(value['bookmarks']);
    }

    return EpubLibraryStatistics(
      totalBooks: total,
      finishedBooks: finished,
      readingBooks: reading,
      unreadBooks: unread,
      averageProgress: total == 0 ? 0 : progressSum / total,
      totalAnnotations: annotations,
      totalBookmarks: bookmarks,
    );
  }

  static int _validEntries(Object? value) =>
      value is List ? value.whereType<Map>().length : 0;
}
