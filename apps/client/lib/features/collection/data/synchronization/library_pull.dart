import 'dart:convert';

import '../../../../core/network/acervo_api.dart';
import '../../../../core/errors/library_failure.dart';
import 'copy_download.dart' show Row;

typedef Snapshot = ({
  List manifest,
  Map<String, Row> copies,
  Map<String, Row> shelves,
});

/// Builds an isolated snapshot. Only the caller can commit under the write lock.
class LibraryPull {
  const LibraryPull(this.remote, this.root);
  final AcervoApi remote;
  final String root;
  Future<Snapshot?> fetch({
    required Map<String, Row> collections,
    required Map<String, Row> copies,
    required Map<String, Row> previousShelves,
    required bool Function() cancelled,
    required Future<Map<String, Row>?> Function(String, String) downloadPages,
  }) async {
    Future<List> manifest() async =>
        await remote.request(root, query: {'revisions': '1'}) as List;
    if (cancelled()) return null;
    final list = await manifest();
    if (cancelled()) return null;
    final ids = <String>{};
    for (final entry in list) {
      if (entry is! Map || entry['id'] is! String || !ids.add(entry['id'])) {
        throw const LibraryFailure('Lista de acervos inválida.');
      }
    }
    final unchanged = {
      for (final a in list)
        if (a['revision'] != null &&
            a['revision'] == collections[a['id']]?['revision'])
          a['id'],
    };
    if (unchanged.length == list.length && list.length == collections.length) {
      return null;
    }
    final fresh = <String, Row>{};
    final shelves = <String, Row>{};
    for (final c in copies.values) {
      if (unchanged.contains(c['collection'])) fresh[c['id']] = c;
    }
    for (final s in previousShelves.values) {
      if (unchanged.contains(s['collection'])) shelves[s['id']] = s;
    }
    for (final a in list) {
      if (cancelled()) return null;
      if (unchanged.contains(a['id'])) continue;
      final base = '$root/${a['id']}';
      for (final item in await remote.request('$base/shelves') as List) {
        shelves[item['id']] = {...item as Row, 'collection': a['id']};
      }
      if (cancelled()) return null;
      if (a['syncPageSize'] == 500 && a['revision'] is String) {
        final rows = await downloadPages(a['id'], a['revision']);
        if (rows == null) return null;
        fresh.addAll(rows);
        continue;
      }
      int? offset = 0;
      while (offset != null) {
        if (cancelled()) return null;
        final page = await remote.request(
          '$root/${a['id']}/copies',
          query: {'offset': '$offset', 'includeArchived': '1'},
        ) as Row;
        for (final row in page['items']) {
          fresh[row['id']] = {
            ...row as Row,
            'collection': a['id'],
            'events': copies[row['id']]?['events'],
          };
        }
        final next = page['nextOffset'] as int?;
        if (next != null && next <= offset) throw const FormatException();
        offset = next;
      }
      for (int start = 0; ; start += 200) {
        if (cancelled()) return null;
        final items = await remote.request(
          '$base/inventory',
          query: {'offset': '$start'},
        ) as List;
        for (final item in items) {
          fresh[item['id']]?['inventory'] = item;
        }
        if (items.length < 200) break;
      }
    }
    if (cancelled()) return null;
    if ((list.isEmpty || list.any((a) => a['revision'] != null)) &&
        jsonEncode(list) != jsonEncode(await manifest())) {
      throw const LibraryFailure('Acervo mudou durante a sincronização.');
    }

    return (manifest: list, copies: fresh, shelves: shelves);
  }
}
