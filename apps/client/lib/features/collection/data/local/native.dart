import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'vault.dart';

Future<LibraryVault?> openNativeVault(String owner) async {
  if (!Platform.isAndroid) return null;
  final id = sha256.convert(utf8.encode(owner)).toString();
  final file = File(
    '${(await getApplicationSupportDirectory()).path}/acervo-$id.db',
  );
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
  );
}
