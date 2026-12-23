import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import 'guest_library.dart';

const maxBackupBytes = 32000000;
const maxBackupCopies = 50000;

String backupDigest(List<dynamic> copies) =>
    sha256.convert(utf8.encode(jsonEncode(copies))).toString();

Uint8List? _serialize((List<GuestCopy>, int) input) {
  final (books, limit) = input;
  if (books.length > maxBackupCopies) {
    throw const FormatException('O backup excede 50 mil exemplares.');
  }
  // Positional rows avoid repeating field names on every copy. Each
  // independently validated block can be recovered without trusting its peers.
  final blocks = <Map<String, dynamic>>[];
  var payloadBytes = 0;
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
        if (v.paidCurrency.code != 'BRL' ||
            v.valueCurrency.code != 'BRL' ||
            b.publisher.isNotEmpty ||
            b.editionLabel.isNotEmpty) ...[
          v.paidCurrency.code,
          v.valueCurrency.code,
        ],
        if (b.publisher.isNotEmpty || b.editionLabel.isNotEmpty) ...[
          b.publisher,
          b.editionLabel,
        ],
      ];
    }).toList();
    final payload = jsonEncode(rows);
    payloadBytes += utf8.encode(payload).length;
    if (payloadBytes > limit) return null;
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
  return bytes.length > limit ? null : bytes;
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
      if (r is! List || (r.length != 14 && r.length != 16 && r.length != 18)) {
        throw invalid;
      }
      final b = GuestCopy.fromJson({
        'id': r[0],
        'title': r[1],
        'author': r[2],
        'location': r[3],
        'isbn': r[4],
        'condition': r[5],
        if (r.length == 18) 'publisher': r[16],
        if (r.length == 18) 'editionLabel': r[17],
        'inventory': {
          'series': r[6],
          'volume': r[7],
          'total': r[8],
          'paid': r[9],
          'value': r[10],
          'date': r[11],
          'source': r[12],
          'history': r[13],
          if (r.length >= 16) 'paidCurrency': r[14],
          if (r.length >= 16) 'valueCurrency': r[15],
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

Future<Uint8List> exportBackup(List<GuestCopy> books) async {
  final bytes = await compute(_serialize, (books, maxBackupBytes));
  if (bytes == null) {
    throw const FormatException('O backup excede o limite por arquivo.');
  }
  return bytes;
}

/// Each JSON is independently importable by the existing v2 reader.
Stream<Uint8List> backupVolumes(
  List<GuestCopy> books, {
  int byteLimit = maxBackupBytes,
}) async* {
  RangeError.checkValueInInterval(byteLimit, 1, maxBackupBytes);
  final snapshot = List<GuestCopy>.of(books, growable: false);
  var start = 0;
  do {
    var end = (start + maxBackupCopies).clamp(0, snapshot.length);
    while (true) {
      final bytes = await compute(_serialize, (
        snapshot.sublist(start, end),
        byteLimit,
      ));
      if (bytes != null) {
        yield bytes;
        start = end;
        break;
      }
      if (end - start <= 1) {
        throw FormatException(
          'O exemplar ${start + 1} excede o limite de ${byteLimit ~/ 1000000} MB por arquivo.',
        );
      }
      end = start + (end - start) ~/ 2;
    }
  } while (start < snapshot.length);
}
