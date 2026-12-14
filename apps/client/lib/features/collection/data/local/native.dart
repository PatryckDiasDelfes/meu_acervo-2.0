import 'package:sqlite3/sqlite3.dart';

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'vault.dart';

Future<LibraryVault?> openNativeVault(
  String owner, {
  bool background = false,
}) async {
  if (!Platform.isAndroid) return null;
  final id = sha256.convert(utf8.encode(owner)).toString();
  final file = File(
    '${(await getApplicationSupportDirectory()).path}/acervo-$id.db',
  );
  if (background && !await file.exists()) return null;
  final lease = sqlite3.open('${file.path}.guard');
  try {
    for (int attempt = 0; ; attempt++) {
      try {
        lease.execute('BEGIN IMMEDIATE');
        break;
      } on SqliteException catch (e) {
        if (e.resultCode != 5 || background || attempt >= 100) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    const storage = FlutterSecureStorage();
    final name = 'library_key_$id';
    var encoded = await storage.read(key: name);
    if (encoded == null) {
      if (await file.exists()) throw StateError('Chave ausente');
      encoded = base64Encode(
        await (await AesGcm.with256bits().newSecretKey()).extractBytes(),
      );
      await storage.write(key: name, value: encoded);
    }
    return LibraryVault(
      NativeDatabase.createInBackground(file),
      SecretKey(base64Decode(encoded)),
      release: lease.dispose,
    );
  } catch (_) {
    lease.dispose();
    rethrow;
  }
}
