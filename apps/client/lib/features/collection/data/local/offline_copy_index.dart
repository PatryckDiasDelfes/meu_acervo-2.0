import 'package:flutter/foundation.dart' show debugPrint;

import 'copy_pages.dart';
import 'vault.dart';

/// Indexes belong to one library. Invalidation also cancels stale builds.
class OfflineCopyIndex {
  OfflineCopyIndex(this._source, this._database);
  final Map<String, Row> Function() _source;
  final LibraryVault? Function() _database;
  Map<String, Row> get _copies => _source();
  final browse = LibraryBrowse();
  bool _closed = false;
  Future<void> close() async {
    _closed = true;
    invalidate();
    await _indexing;
  }

  final _pages = CopyPages();
  int _generation = 0;
  List<Row>? _ordered;
  Map<String, int>? _buckets;
  Future<void>? _indexing;
  void invalidate() {
    browse.invalidate();
    _generation++;
    _ordered = null;
    _buckets = null;
    _pages.clear();
  }

  Future<void> _buildIndex(LibraryVault vault, int generation) async {
    final ordered = _copies.values.toList(growable: false);
    final buckets = <String, int>{};
    final ids = <int>[];
    final slice = Stopwatch()..start();
    for (final row in ordered) {
      ids.add(
        row['archived'] == true
            ? -1
            : buckets.putIfAbsent(row['collection'], () => buckets.length),
      );
      if (slice.elapsedMilliseconds >= 4) {
        await Future<void>.delayed(Duration.zero);
        if (generation != _generation || _closed) return;
        slice.reset();
      }
    }
    await vault.indexCopies(ids);
    if (generation == _generation && !_closed) {
      _ordered = ordered;
      _buckets = buckets;
    }
  }

  Future<List<Row>> read(
    String collection,
    int offset,
    int limit, {
    String term = '',
    String? edition,
    String? category,
  }) async {
    final vault = _database();
    if (vault != null &&
        _copies.length >= 2000 &&
        term.isEmpty &&
        edition == null &&
        category == null) {
      // Keep the first frame independent from SQLite index construction.
      if (_ordered == null && _indexing == null) {
        _indexing = _buildIndex(vault, _generation)
            .catchError((Object _) {
              debugPrint('Índice temporário indisponível.');
            })
            .whenComplete(() {
              _indexing = null;
            });
      }
      final ordered = _ordered;
      final bucket = _buckets?[collection];
      if (ordered != null && bucket != null) {
        final positions = await vault.copyOrdinals(bucket, offset, limit);
        if (identical(ordered, _ordered)) {
          return [for (final i in positions) ordered[i]];
        }
      }
    }
    return _pages.read(
      _copies.values,
      collection,
      offset,
      limit,
      term: term,
      edition: edition,
      category: category,
    );
  }
}
