import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import 'guest_library.dart';

const maxBackupBytes = 32000000;
const maxBackupCopies = 50000;

String backupDigest(List<dynamic> copies) =>
    sha256.convert(utf8.encode(jsonEncode(copies))).toString();

Uint8List _serialize(List<GuestCopy> books) {
  if (books.length > maxBackupCopies) {
    throw const FormatException('O backup excede 50 mil exemplares.');
  }
  // Positional rows avoid repeating field names on every copy. Each
  // independently validated block can be recovered without trusting its peers.
  final blocks = <Map<String, dynamic>>[];
  for (var i = 0; i < books.length; i += 500) {
    final rows = books.skip(i).take(500).map((b) {
      final v = b.inventory;
      return [
        b.id,
        b.title,
        b.author,
        b.location,
        b.isbn,
        b.condition,
        v.series,
        v.volume,
        v.total,
        v.paid,
        v.value,
        v.date,
        v.source,
        v.history,
      ];
    }).toList();
    final payload = jsonEncode(rows);
    blocks.add({'data': payload, 'sha256': _hash(blocks.length, payload)});
  }
  final bytes = utf8.encode(
    jsonEncode({
      'format': 'meu-acervo-visitante',
      'version': 2,
      'count': books.length,
      'blocks': blocks,
    }),
  );
  if (bytes.length > maxBackupBytes) {
    throw const FormatException(
      'O backup excede o limite de restauração de 32 MB.',
    );
  }
  return bytes;
}

String _hash(int index, String payload) =>
    sha256.convert(utf8.encode('$index|$payload')).toString();

typedef ImportPreview = ({List<GuestCopy> books, int rejected});

ImportPreview decodeBlocks(Map<String, dynamic> doc) {
  const invalid = FormatException('Backup inválido ou incompleto.');
  final blocks = doc['blocks'];
  final count = doc['count'];
  if (count is! int ||
      count < 0 ||
      count > maxBackupCopies ||
      blocks is! List ||
      blocks.length != (count + 499) ~/ 500) {
    throw invalid;
  }
  final books = <GuestCopy>[];
  final ids = <String>{};
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    if (block is! Map) continue;
    final data = block['data'];
    if (data is! String || _hash(i, data) != block['sha256']) continue;
    final rows = jsonDecode(data);
    if (rows is! List || rows.length != (count - i * 500).clamp(0, 500)) {
      throw invalid;
    }
    for (final r in rows) {
      if (r is! List || r.length != 14) throw invalid;
      final b = GuestCopy.fromJson({
        'id': r[0],
        'title': r[1],
        'author': r[2],
        'location': r[3],
        'isbn': r[4],
        'condition': r[5],
        'inventory': {
          'series': r[6],
          'volume': r[7],
          'total': r[8],
          'paid': r[9],
          'value': r[10],
          'date': r[11],
          'source': r[12],
          'history': r[13],
        },
      });
      if (b.id.trim().isEmpty || b.title.trim().isEmpty || !ids.add(b.id)) {
        throw invalid;
      }
      books.add(b);
    }
  }
  if (count > 0 && books.isEmpty) throw invalid;
  return (books: books, rejected: count - books.length);
}

Future<Uint8List> exportBackup(List<GuestCopy> books) =>
    compute(_serialize, books);
