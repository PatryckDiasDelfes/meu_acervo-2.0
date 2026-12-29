part of 'offline_library.dart';

extension _OfflineQueries on OfflineLibrary {
  Future<Object?> _query(
    String path,
    List<String> parts,
    Map<String, String>? query,
  ) async {
    final offset = int.tryParse(query?['offset'] ?? '0');
    if (offset == null || offset < 0) {
      throw const LibraryFailure('Posição de consulta inválida.');
    }
    if (parts.last == 'location') {
      final c = _copies[parts[4]];
      if (c == null || c['collection'] != parts[2]) {
        throw const LibraryFailure('Atualize o exemplar.');
      }
      if (!offline && pending == 0 && !parts[4].startsWith('local-')) {
        try {
          return await remote.request(
            path,
            timeout: const Duration(seconds: 4),
          );
        } on LibraryFailure catch (e) {
          if (e.statusCode != null && e.statusCode! < 500) rethrow;
        }
      }
      return {'shelf': _shelves[c['shelfId']], 'loaned': c['loaned'] == true};
    }
    if (path == OfflineLibrary.root) return _collections.values.toList();
    if (parts.last == 'shelves') {
      return _shelves.values.where((s) => s['collection'] == parts[2]).toList();
    }
    if (parts.last == 'inventory') {
      _Row inventory(_Row c) => {
        ...?c['inventory'] as _Row?,
        'id': c['id'],
        'title': c['edition']['title'],
        'author': c['edition']['author'],
        'location': c['shelf'],
        'shelfId': c['shelfId'],
        'condition': c['inventory']?['condition'] ?? '',
        'metadataVersion': c['inventory']?['metadataVersion'] ?? 0,
        'events': c['events'] ?? [],
      };
      if (parts.length == 4) {
        return (await _index.read(
          parts[2],
          offset,
          200,
        )).map(inventory).toList();
      }
      final c = _copies[parts[4]];
      if (c == null || c['collection'] != parts[2]) {
        throw const LibraryFailure('Atualize o exemplar.');
      }
      if (!offline && pending == 0 && !parts[4].startsWith('local-')) {
        try {
          final data = await remote.request(path) as _Row;
          await _locked(() async {
            if (!_closed && _copies[parts[4]] == c) {
              c['events'] = data['events'];
              c['inventory'] = data;
              await _save({'copies:${parts[4]}': c});
            }
          });
          return data;
        } on LibraryFailure catch (e) {
          if (e.statusCode != null && e.statusCode! < 500) rethrow;
        }
      }
      return inventory(c);
    }
    final catalog = path == 'catalog/editions';
    if (catalog &&
        !offline &&
        !_queue.any((o) => o['path'].startsWith('catalog/'))) {
      try {
        final page = await remote.request(
          path,
          query: query,
          timeout: const Duration(seconds: 4),
        ) as _Row;
        if (!_closed && !_queue.any((o) => o['path'].startsWith('catalog/'))) {
          for (final e in page['items']) {
            _editions[e['id']] = e;
          }
          return page;
        }
      } on LibraryFailure catch (e) {
        if ([400, 404].contains(e.statusCode)) rethrow;
        offline = true;
        _schedule(4);
        _signal();
      }
    }
    final q = LibrarySearch.normalize(query?['q'] ?? '');

    final edition = query?['editionId'], category = query?['category'];
    final rows = catalog
        ? _editions.values
              .where(
                (e) =>
                    (edition == null || e['id'] == edition) &&
                    (category == null || e['category'] == category) &&
                    (q.isEmpty || CopyPages.matchesText(e, e['shelf'], q)),
              )
              .skip(offset)
              .take(51)
              .toList()
        : browseByTitle && edition == null
        ? await browse.read(
            _copies.values,
            parts[2],
            offset,
            51,
            term: q,
            category: category,
          )
        : await _index.read(
            parts[2],
            offset,
            51,
            term: q,
            edition: edition,
            category: category,
          );
    return {
      'items': rows.take(50).toList(),
      'nextOffset': rows.length > 50 ? offset + 50 : null,
    };
  }
}
