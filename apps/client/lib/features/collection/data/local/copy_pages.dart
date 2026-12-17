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

  Future<List<Row>>? _preparing;
  List<Row>? _sorted;
  int get count => _sorted?.length ?? 0;
  void invalidate() {
    _preparing = null;
    _sorted = null;
    _pages.clear();
  }

  void selectShelf(String? value) {
    shelf = value;
    _pages.clear();
  }

  void reverse() {
    descending = !descending;
    _pages.clear();
  }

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
    if (_sorted == null) {
      final task = _preparing ??= _prepare(source, collection);
      final prepared = await task;
      if (!identical(_preparing, task)) return [];
      _sorted = prepared;
    }
    final rows = descending ? _sorted!.reversed : _sorted!;
    final selected = shelf;
    return _pages.read(
      selected == null
          ? rows
          : rows.where((row) => (row['shelf'] ?? '') == selected),
      collection,
      offset,
      limit,
      term: term,
      category: category,
    );
  }
}
