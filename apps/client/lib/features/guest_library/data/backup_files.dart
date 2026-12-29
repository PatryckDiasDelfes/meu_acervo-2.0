import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'backup.dart';
import 'guest_library.dart';

typedef BackupWriter = Future<String?> Function(String name, Uint8List bytes);

Future<String?> _write(String name, Uint8List bytes) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return FileSaver.instance.saveAs(
      name: name,
      bytes: bytes,
      fileExtension: 'json',
      mimeType: MimeType.json,
    );
  }
  return FileSaver.instance.saveFile(
    name: name,
    bytes: bytes,
    fileExtension: 'json',
    mimeType: MimeType.json,
  );
}

Future<String> saveGuestBackup(GuestLibrary library, List<GuestCopy> books) =>
    saveBackupFiles(
      'meu-acervo-visitante',
      books,
      readPersonalCover: library.personalCoverFor,
    );

/// Keep one volume in memory and never announce success after a partial write.
Future<String> saveBackupFiles(
  String prefix,
  List<GuestCopy> books, {
  BackupWriter writer = _write,
  Future<Uint8List?> Function(GuestCopy)? readPersonalCover,
}) async {
  final batch = DateTime.now().microsecondsSinceEpoch;
  var saved = 0;
  String incomplete(String reason) => saved == 0
      ? reason
      : 'Backup incompleto. ${saved == 1 ? "Uma parte salva" : "$saved partes salvas"}. $reason';
  try {
    await for (final bytes in backupVolumes(
      books,
      readPersonalCover: readPersonalCover,
    )) {
      final name =
          '$prefix-$batch-parte-${(saved + 1).toString().padLeft(3, "0")}';
      final path = await writer(name, bytes);
      if (path == null) return incomplete('Exportação cancelada.');
      if (path.isEmpty || path.startsWith('Something went wrong')) {
        return incomplete('O dispositivo não confirmou a gravação do arquivo.');
      }
      saved++;
    }
  } on FormatException catch (e) {
    return incomplete(e.message);
  } catch (_) {
    return incomplete(
      'Falha ao salvar a parte ${saved + 1}. Confira o espaço e a permissão de gravação.',
    );
  }
  return saved == 1
      ? 'Backup exportado em JSON.'
      : 'Backup salvo em $saved partes. Para restaurar, importe cada arquivo JSON no mesmo acervo.';
}
