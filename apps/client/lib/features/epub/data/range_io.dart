import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'range_source.dart';

/// Verify and read from the same handle. No path crosses the WebView bridge.
Future<RangeSource?> openVerified(String path, String hash) async {
  final file = await File(path).open();
  try {
    Stream<List<int>> chunks() async* {
      while (true) {
        final bytes = await file.read(65536);
        if (bytes.isEmpty) return;
        yield bytes;
      }
    }

    final digest = await sha256.bind(chunks()).first;
    if (digest.toString() != hash) throw const FormatException('EPUB alterado');
    return _Source(file, await file.length());
  } catch (_) {
    await file.close();
    rethrow;
  }
}

class _Source implements RangeSource {
  _Source(this.file, this.size);
  final RandomAccessFile file;
  @override
  final int size;
  Future<void> _tail = Future.value();
  bool closed = false;
  @override
  Future<Uint8List> read(int offset, int length) {
    if (closed ||
        offset < 0 ||
        length <= 0 ||
        length > 131072 ||
        offset + length > size) {
      throw RangeError('Intervalo inválido');
    }
    final next = _tail.then((_) async {
      await file.setPosition(offset);
      final bytes = await file.read(length);
      if (bytes.length != length) {
        throw const FormatException('EPUB incompleto');
      }
      return bytes;
    });
    _tail = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  @override
  Future<void> close() async {
    if (closed) return;
    closed = true;
    await _tail;
    await file.close();
  }
}
