/// Canonical grouping precedence shared by local and authenticated libraries.
/// A catalog work identity wins over a free-text series label. If neither is
/// known, editions remain isolated rather than being merged by title guesses.
abstract final class LibraryGrouping {
  static String key({
    String? workId,
    String? series,
    required String editionId,
  }) {
    final canonicalWork = workId?.trim();
    if (canonicalWork != null && canonicalWork.isNotEmpty) {
      return 'work:${canonicalWork.toLowerCase()}';
    }
    final manualSeries = (series ?? '').trim().toLowerCase();
    if (manualSeries.isNotEmpty) return 'series:$manualSeries';
    return 'edition:$editionId';
  }

  static Map<K, List<T>> groupBy<T, K>(
    Iterable<T> items,
    K Function(T item) keyOf,
  ) {
    final groups = <K, List<T>>{};
    for (final item in items) {
      (groups[keyOf(item)] ??= <T>[]).add(item);
    }
    return groups;
  }
}
