import 'dart:typed_data';

/// Shares pending reads. Only the current request can populate the LRU.
class CoverCache {
  CoverCache({
    this.maxBytes = 8 * 1024 * 1024,
    this.maxEntries = 32,
    this.cacheMisses = true,
  }) : assert(maxEntries > 0),
       assert(maxBytes >= 0);

  final bool cacheMisses;
  final int maxBytes, maxEntries;
  final _entries = <String, Future<Uint8List?>>{};
  final _sizes = <String, int>{};
  int _bytes = 0;

  Future<Uint8List?> load(String id, Future<Uint8List?> Function() read) {
    final cached = _entries.remove(id);
    if (cached != null) return _entries[id] = cached;
    late final Future<Uint8List?> request;
    request = Future.sync(read).then(
      (data) {
        if (identical(_entries[id], request)) {
          final size = data?.buffer.lengthInBytes ?? 0;
          if (size > maxBytes || (data == null && !cacheMisses)) {
            remove(id);
          } else {
            _sizes[id] = size;
            _bytes += size;
            while (_bytes > maxBytes) {
              remove(_entries.keys.first);
            }
          }
        }
        return data;
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_entries[id], request)) remove(id);
        Error.throwWithStackTrace(error, stack);
      },
    );
    _entries[id] = request;
    if (_entries.length > maxEntries) remove(_entries.keys.first);
    return request;
  }

  void remove(String id) {
    _entries.remove(id);
    _bytes -= _sizes.remove(id) ?? 0;
  }

  void removeWhere(bool Function(String) matches) {
    for (final key in _entries.keys.where(matches).toList()) {
      remove(key);
    }
  }

  void clear() {
    _entries.clear();
    _sizes.clear();
    _bytes = 0;
  }
}
