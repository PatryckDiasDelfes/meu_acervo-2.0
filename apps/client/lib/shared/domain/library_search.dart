/// Shared search contract for visitor and authenticated library views.
///
/// Queries are trimmed and lower-cased, then matched as a substring against
/// the same space-joined searchable fields. Accent folding is intentionally
/// not applied: the authenticated SQL query uses PostgreSQL lower()/strpos().
abstract final class LibrarySearch {
  static String normalize(String? value) => (value ?? '').trim().toLowerCase();

  static String document(Iterable<String?> fields) =>
      fields.map(normalize).where((field) => field.isNotEmpty).join(' ');

  static bool contains(String document, String? query) {
    final term = normalize(query);
    return term.isEmpty || normalize(document).contains(term);
  }

  static int compareTitles(String left, String right) => left.compareTo(right);

  /// Same deterministic tie-break order used by the authenticated SQL query:
  /// title, edition label, ISBN, then physical-copy identifier.
  static int compareLibraryEntries({
    required String titleA,
    required String labelA,
    required String isbnA,
    required String idA,
    required String titleB,
    required String labelB,
    required String isbnB,
    required String idB,
  }) {
    final values = [
      normalize(titleA).compareTo(normalize(titleB)),
      normalize(labelA).compareTo(normalize(labelB)),
      normalize(isbnA).compareTo(normalize(isbnB)),
      idA.compareTo(idB),
    ];
    return values.firstWhere((value) => value != 0, orElse: () => 0);
  }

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
