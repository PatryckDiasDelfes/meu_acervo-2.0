import '../../../../core/network/acervo_api.dart';

typedef Row = Map<String, dynamic>;

/// Keeps only a verified prefix while the same account and revision are open.
class CopyDownload {
  CopyDownload(this.collection, this.revision);
  final String collection;
  final String revision;
  final rows = <String, Row>{};
  String? _after;

  Future<bool> fetch(
    AcervoApi api,
    Map<String, Row> local,
    bool Function() interrupted,
    void Function(int) progress,
  ) async {
    final ids =
        local.keys
            .where(
              (id) =>
                  local[id]!['collection'] == collection &&
                  local[id]!['digest'] != null &&
                  (_after == null || id.compareTo(_after!) > 0),
            )
            .toList()
          ..sort();
    var index = 0;
    do {
      if (interrupted()) return false;
      final page = await api.request(
        'collection/acervos/$collection/sync',
        body: {
          if (_after != null) 'after': _after,
          'known': [
            for (final id in ids.skip(index).take(500)) local[id]!['digest'],
          ],
        },
      ) as Row;
      final items = page['items'] as List;
      final next = page['next'] as String?;
      var last = _after;
      final additions = <String, Row>{};
      for (final item in items.cast<Row>()) {
        final id = item['id'] as String;
        if (last != null && id.compareTo(last) <= 0) {
          throw const FormatException();
        }
        last = id;
        final previous = local[id];
        if (item['edition'] == null) {
          if (previous == null || previous['digest'] != item['digest']) {
            throw const FormatException();
          }
          additions[id] = previous;
        } else {
          additions[id] = {
            ...item,
            'collection': collection,
            'events': previous?['events'],
          };
        }
      }
      if (next != null && (next != last || items.isEmpty)) {
        throw const FormatException();
      }
      rows.addAll(additions);
      progress(rows.length);
      _after = next;
      while (index < ids.length &&
          next != null &&
          ids[index].compareTo(next) <= 0) {
        index++;
      }
    } while (_after != null);
    return true;
  }
}
