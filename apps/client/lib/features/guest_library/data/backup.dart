import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;

import 'guest_library.dart';

const maxBackupBytes = 5000000;
const maxBackupCopies = 50000;

String backupDigest(List<dynamic> copies) =>
    sha256.convert(utf8.encode(jsonEncode(copies))).toString();

Uint8List _serialize(List<GuestCopy> books) {
  if (books.length > maxBackupCopies) {
    throw const FormatException('O backup excede 50 mil exemplares.');
  }
  final rows = books.map((book) => book.toJson()).toList();
  final bytes = utf8.encode(
    jsonEncode({
      'format': 'meu-acervo-visitante',
      'version': 1,
      'copies': rows,
      'sha256': backupDigest(rows),
    }),
  );
  if (bytes.length > maxBackupBytes) {
    throw const FormatException(
      'O backup excede o limite de restauração de 5 MB.',
    );
  }
  return bytes;
}

Future<Uint8List> exportBackup(List<GuestCopy> books) =>
    compute(_serialize, books);
