import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String?> saveEpubBinary(String id, Uint8List bytes) async {
  final support = await getApplicationSupportDirectory();
  final directory = Directory(
    '${support.path}${Platform.pathSeparator}epub_books',
  );
  await directory.create(recursive: true);
  final file = File(
    '${directory.path}${Platform.pathSeparator}$id.epub',
  );
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<Uint8List?> readEpubBinary(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<void> deleteEpubBinary(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}
