import 'dart:convert';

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

  /// Safe grouping key for visitor copies. An ISBN is a stable edition
  /// identity; without one, keep physical copies separate instead of guessing
  /// that matching titles/authors represent the same edition.
  static String guestEditionKey({
    String? isbn,
    String? localEditionId,
    required String copyId,
  }) {
    final normalizedIsbn = (isbn ?? '')
        .replaceAll(RegExp(r'[\\s-]'), '')
        .toUpperCase();
    if (normalizedIsbn.isNotEmpty) return 'isbn:$normalizedIsbn';
    final localId = localEditionId?.trim();
    if (localId != null && localId.isNotEmpty) return 'local-edition:$localId';
    return 'copy:$copyId';
  }

  /// Stable edition identity shared by local snapshots and API projections.
  /// ISBN is preferred; without it, use the same normalized title/author pair.
  static String editionKey({
    String? isbn,
    required String title,
    String? author,
    required String editionId,
  }) {
    final normalizedIsbn = (isbn ?? '')
        .replaceAll(RegExp(r'[\s-]'), '')
        .toUpperCase();
    if (normalizedIsbn.isNotEmpty) return 'isbn:$normalizedIsbn';
    final normalizedTitle = title.trim().toLowerCase();
    final normalizedAuthor = (author ?? '').trim().toLowerCase();
    if (normalizedTitle.isNotEmpty || normalizedAuthor.isNotEmpty) {
      return 'work-edition:${jsonEncode([normalizedTitle, normalizedAuthor])}';
    }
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
