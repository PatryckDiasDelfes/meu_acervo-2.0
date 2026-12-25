/// Shared search contract for visitor and authenticated library views.
///
/// Queries are trimmed and lower-cased, then matched as a substring against
/// the same space-joined searchable fields. Accent folding is intentionally
/// not applied: the authenticated SQL query uses PostgreSQL lower()/strpos().
abstract final class LibrarySearch {
  static String normalize(String? value) =>
      (value ?? '').trim().toLowerCase();

  static String document(Iterable<String?> fields) => fields
      .map(normalize)
      .where((field) => field.isNotEmpty)
      .join(' ');

  static bool contains(String document, String? query) {
    final term = normalize(query);
    return term.isEmpty || normalize(document).contains(term);
  }

  static int compareTitles(String left, String right) => left.compareTo(right);

  /// Stable insertion-ordered grouping shared by both library sessions.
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
