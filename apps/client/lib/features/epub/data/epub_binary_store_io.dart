import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<Directory> _managedDirectory() async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}${Platform.pathSeparator}epub_books');
}

Future<String?> saveEpubBinary(String id, Uint8List bytes) async {
  final directory = await _managedDirectory();
  await directory.create(recursive: true);
  final file = File('${directory.path}${Platform.pathSeparator}$id.epub');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<Uint8List?> readEpubBinary(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.readAsBytes();
}

Future<int?> epubBinaryLength(String path) async {
  final file = File(path);
  if (!await file.exists()) return null;
  return file.length();
}

Future<bool> isManagedEpubBinary(String path) async {
  final file = File(path).absolute;
  final directory = await _managedDirectory();
  final root = directory.absolute.path;
  final parent = file.parent.path;
  if (parent != root || !file.path.toLowerCase().endsWith('.epub')) {
    return false;
  }
  if (!await file.exists()) return true;
  final canonicalRoot = await directory.resolveSymbolicLinks();
  if (canonicalRoot != root) return false;
  final canonicalFile = await file.resolveSymbolicLinks();
  return File(canonicalFile).parent.path == canonicalRoot;
}

Future<void> deleteEpubBinary(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}
