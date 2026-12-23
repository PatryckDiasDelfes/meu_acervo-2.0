import 'package:meu_acervo/core/performance/worker.dart';

typedef Row = Map<String, dynamic>;

/// Holds one lazy result per account. Discard before mutating the source.
class CopyPages {
  (String, String, String?, String?)? _key;
  Iterator<Row>? _remaining;
  final _matches = <Row>[];

  void clear() {
    _key = null;
    _remaining = null;
    _matches.clear();
  }

  List<Row> read(
    Iterable<Row> source,
    String collection,
    int offset,
    int limit, {
    String term = '',
    String? edition,
    String? category,
  }) {
    final key = (collection, term, edition, category);
    if (_key != key) {
      clear();
      _key = key;
      _remaining = source.iterator;
    }
    final cursor = _remaining;
    if (cursor != null) {
      while (_matches.length < offset + limit) {
        if (!cursor.moveNext()) {
          _remaining = null;
          break;
        }
        final row = cursor.current;
        if (row['collection'] != collection || row['archived'] == true) {
          continue;
        }
        final e = row['edition'] as Row;
        if (edition != null && e['id'] != edition) continue;
        if (category != null && e['category'] != category) continue;
        if (term.isNotEmpty && !matchesText(e, row['shelf'], term)) continue;
        _matches.add(row);
      }
    }
    return _matches.skip(offset).take(limit).toList(growable: false);
  }

  static bool matchesText(Row e, Object? shelf, String term) => [
    e['title'],
    e['author'],
    e['publisher'],
    e['isbn'],
    e['label'],
    shelf,
  ].whereType<String>().join(' ').toLowerCase().contains(term);
}

/// One title index per active collection, shared by all search pages.
class LibraryBrowse {
  String? shelf;
  bool descending = false;
  bool Function(String)? _reading;
  bool get hasReadingFilter => _reading != null;
  String? _collection;
  final _pages = CopyPages();
  static final _worker = BurstWorker(_sort);
  static List<int> _sort(List<(String, String, int)> keys) {
    keys.sort((a, b) {
      final title = a.$1.compareTo(b.$1);
      return title == 0 ? a.$2.compareTo(b.$2) : title;
    });
    return keys.map((key) => key.$3).toList(growable: false);
  }

  Future<List<Row>> _prepare(Iterable<Row> source, String collection) async {
    final rows = [
      for (final row in source)
        if (row['collection'] == collection && row['archived'] != true) row,
    ];
    final keys = [
      for (final (i, row) in rows.indexed)
        (
          (row['edition']['title'] as String).toLowerCase(),
          row['id'] as String,
          i,
        ),
    ];
    final order = keys.length >= 1000 ? await _worker.run(keys) : _sort(keys);
    return [for (final i in order) rows[i]];
  }

  // A cold first page needs only the smallest (or largest) matching prefix.
  // Keep the full sortable index for subsequent pages and reusable searches.
  List<Row> _firstPage(
    Iterable<Row> source,
    String collection,
    int limit,
    String term,
    String? category,
  ) {
    final prefix = <(String, String, Row)>[];
    var total = 0;
    final selected = shelf;
    for (final row in source) {
      if (row['collection'] != collection || row['archived'] == true) continue;
      total++;
      if (selected != null && (row['shelf'] ?? '') != selected) continue;
      final edition = row['edition'] as Row;
      if (_reading?.call(edition['id'] as String) == false) continue;
      if (category != null && edition['category'] != category) continue;
      if (term.isNotEmpty &&
          !CopyPages.matchesText(edition, row['shelf'], term)) {
        continue;
      }
      final title = (edition['title'] as String).toLowerCase();
      final id = row['id'] as String;
      int compare((String, String, Row) other) {
        final byTitle = title.compareTo(other.$1);
        final order = byTitle == 0 ? id.compareTo(other.$2) : byTitle;
        return descending ? -order : order;
      }

      if (prefix.length == limit && compare(prefix.last) >= 0) continue;
      var low = 0;
      var high = prefix.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        if (compare(prefix[middle]) > 0) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      if (prefix.length == limit) prefix.removeLast();
      prefix.insert(low, (title, id, row));
    }
    _firstTotal = total;
    return [for (final entry in prefix) entry.$3];
  }

  Future<List<Row>>? _preparing;
  List<Row>? _sorted;
  int _firstTotal = 0;
  int get count => _sorted?.length ?? _firstTotal;
  void invalidate() {
    _preparing = null;
    _sorted = null;
    _firstTotal = 0;
    _pages.clear();
  }

  void selectReading(bool Function(String)? matches) {
    _reading = matches;
    _pages.clear();
  }

  void selectShelf(String? value) {
    shelf = value;
    _pages.clear();
  }

  void selectOrder(bool value) {
    if (descending == value) return;
    descending = value;
    _pages.clear();
  }

  void reverse() => selectOrder(!descending);

  Future<List<Row>> read(
    Iterable<Row> source,
    String collection,
    int offset,
    int limit, {
    String term = '',
    String? category,
  }) async {
    if (_collection != collection) {
      invalidate();
      _collection = collection;
      shelf = null;
    }
    if (_sorted == null && _preparing == null && offset == 0 && limit > 0) {
      return _firstPage(source, collection, limit, term, category);
    }
    if (_sorted == null) {
      final task = _preparing ??= _prepare(source, collection);
      final prepared = await task;
      if (!identical(_preparing, task)) return [];
      _sorted = prepared;
    }
    final rows = descending ? _sorted!.reversed : _sorted!;
    final selected = shelf;
    final reading = _reading;
    final filtered = selected == null && reading == null
        ? rows
        : rows.where(
            (row) =>
                (selected == null || (row['shelf'] ?? '') == selected) &&
                (reading == null ||
                    reading((row['edition'] as Row)['id'] as String)),
          );
    return _pages.read(
      filtered,
      collection,
      offset,
      limit,
      term: term,
      category: category,
    );
  }
}
